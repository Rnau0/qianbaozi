import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config/settings.dart';
import '../i18n/strings.dart';
import '../db/expense_db.dart';
import '../models/expense.dart';
import '../services/json_storage.dart';
import '../services/notification_bridge.dart';
import 'add_expense_page.dart';
import 'import_page.dart';
import 'settings_page.dart';

/// 首页：本月总支出 + 预算进度 + 待确认（通知自动记账）+ 支出列表。
/// 列表支持搜索、按分类筛选、按日期/金额排序——对应课程第四章
/// “JavaScript 数据与函数”（在 Flutter 里是 Dart 集合的 where / sort）。
class HomePage extends StatefulWidget {
  final AppSettings settings;
  final int refreshKey;
  final ValueChanged<bool>? onThemeChanged;
  const HomePage({
    super.key,
    required this.settings,
    this.refreshKey = 0,
    this.onThemeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Expense> _all = [];
  List<Expense> _pending = [];
  String _query = '';
  ExpenseCategory? _filter;
  late String _sort;

  @override
  void initState() {
    super.initState();
    _sort = widget.settings.defaultSort;
    _load();
  }

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    final all = await ExpenseDb.all();
    final pending = await ExpenseDb.pending();
    if (!mounted) return;
    setState(() {
      _all = all.where((e) => e.confirmed).toList();
      _pending = pending;
    });
  }

  List<Expense> get _visible {
    var list = _all;
    if (_filter != null) {
      list = list.where((e) => e.category == _filter).toList();
    }
    if (_query.trim().isNotEmpty) {
      final q = _query.trim();
      list = list
          .where((e) => e.merchant.contains(q) || e.note.contains(q))
          .toList();
    }
    switch (_sort) {
      case 'date_asc':
        list.sort((a, b) => a.date.compareTo(b.date));
      case 'amount_desc':
        list.sort((a, b) => b.amount.compareTo(a.amount));
      case 'amount_asc':
        list.sort((a, b) => a.amount.compareTo(b.amount));
      default:
        list.sort((a, b) => b.date.compareTo(a.date));
    }
    return list;
  }

  double get _monthTotal {
    final now = DateTime.now();
    return _all
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold<double>(0, (s, e) => s + e.amount);
  }

  Future<void> _exportJson() async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/qianbaozi_export_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json',
    );
    await JsonStorage.exportAll(file);
    // share_plus 10.x：类名是 Share，静态方法 shareXFiles。
    await Share.shareXFiles(
      [XFile(file.path)],
      text: '钱袋子账单导出（JSON）',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已导出 JSON，可分享保存；导入时用同一文件。')),
      );
    }
  }

  Future<void> _syncNotifications() async {
    final enabled = await NotificationBridge.isListenerEnabled();
    if (!enabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('尚未授权通知读取权限：请到设置页打开通知自动记账并授权。'),
        ),
      );
      return;
    }
    final n = await NotificationBridge.syncPendingPayments();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(n > 0 ? '抓到 $n 笔待确认支出，请在上方确认。' : '暂无新的支付通知。')),
      );
    }
  }

  Future<void> _confirmPending(Expense e) async {
    await ExpenseDb.update(e.copyWith(confirmed: true));
    await _load();
  }

  Future<void> _deletePending(Expense e) async {
    await ExpenseDb.delete(e.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final budget = widget.settings.monthlyBudget;
    final ratio = budget > 0 ? (_monthTotal / budget).clamp(0.0, 1.0) : 0.0;
    final visible = _visible;
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t('app_title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsPage(
                    settings: widget.settings,
                    onThemeChanged: widget.onThemeChanged,
                  ),
                ),
              );
              _load();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 本月总支出卡片（设计稿第一屏）
            Card(
              color: Colors.teal,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.t('month_total'),
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '¥${_monthTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: ratio,
                      backgroundColor: Colors.white30,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      S.t('budget_used').fill({'budget': budget.toStringAsFixed(0), 'pct': (ratio * 100).toStringAsFixed(0)}),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // 快捷入口：记一笔 / 导入账单 / 导出 / 同步通知
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddExpensePage(
                          settings: widget.settings,
                          onSaved: _load,
                        ),
                      ),
                    );
                    _load();
                  },
                  icon: const Icon(Icons.edit),
                  label: Text(S.t('add_one')),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ImportPage(settings: widget.settings),
                      ),
                    );
                    _load();
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(S.t('import_bill')),
                ),
                OutlinedButton.icon(
                  onPressed: _exportJson,
                  icon: const Icon(Icons.download),
                  label: Text(S.t('export_json')),
                ),
                OutlinedButton.icon(
                  onPressed: _syncNotifications,
                  icon: const Icon(Icons.notifications_active),
                  label: Text(S.t('sync_notify')),
                ),
              ],
            ),
            // 待确认：通知自动记账抓到的，先确认再入库。
            if (_pending.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                S.t('pending_title').fill({'n': _pending.length}),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(S.t('pending_hint')),
              ..._pending.map(
                (e) => Card(
                  color: Colors.orange.shade50,
                  child: ListTile(
                    leading: const Icon(Icons.notifications),
                    title: Text('${e.merchant}  ¥${e.amount.toStringAsFixed(2)}'),
                    subtitle: Text(
                      DateFormat('MM-dd HH:mm').format(e.date),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.check, color: Colors.green),
                          onPressed: () => _confirmPending(e),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePending(e),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              decoration: InputDecoration(
                hintText: S.t('search_hint'),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(S.t('all')),
                    selected: _filter == null,
                    onSelected: (_) => setState(() => _filter = null),
                  ),
                  ...ExpenseCategory.values.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(S.category(c)),
                        selected: _filter == c,
                        onSelected: (_) =>
                            setState(() => _filter = _filter == c ? null : c),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: _sort,
                    items: [
                      DropdownMenuItem(
                        value: 'date_desc',
                        child: Text(S.t('sort_date_desc')),
                      ),
                      DropdownMenuItem(
                        value: 'date_asc',
                        child: Text(S.t('sort_date_asc')),
                      ),
                      DropdownMenuItem(
                        value: 'amount_desc',
                        child: Text(S.t('sort_amount_desc')),
                      ),
                      DropdownMenuItem(
                        value: 'amount_asc',
                        child: Text(S.t('sort_amount_asc')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _sort = v);
                      widget.settings.setDefaultSort(v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  S.t('empty_hint'),
                  textAlign: TextAlign.center,
                ),
              ),
            ...visible.map(
              (e) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Color(e.category.colorValue),
                    child: Text(
                      S.category(e.category)[0],
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  title: Text(e.merchant.isEmpty ? S.category(e.category) : e.merchant),
                  subtitle: Text(
                    '${S.category(e.category)} · ${DateFormat('MM-dd HH:mm').format(e.date)}'
                    '${e.note.isEmpty ? '' : ' · ${e.note}'}',
                  ),
                  trailing: Text(
                    '-¥${e.amount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddExpensePage(
                          settings: widget.settings,
                          existing: e,
                          onSaved: _load,
                        ),
                      ),
                    );
                    _load();
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              S.t('home_note'),
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
