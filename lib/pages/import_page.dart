import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';

import '../config/settings.dart';
import '../db/expense_db.dart';
import '../i18n/strings.dart';
import '../models/expense.dart';
import '../services/bill_import.dart';

/// 账单导入页：选微信 / 支付宝导出的 CSV → 解析 → 预览 → 确认导入。
/// 导入前逐条可改分类，导入时按时间+金额+商家去重，重复的跳过并计数。
class ImportPage extends StatefulWidget {
  final AppSettings settings;
  const ImportPage({super.key, required this.settings});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  List<Expense> _parsed = [];
  int _skipped = 0;
  String _sourceName = '';
  bool _busy = false;

  Future<void> _loadText(String text, String name) async {
    setState(() => _busy = true);
    try {
      final result = BillImport.parseCsv(text);
      setState(() {
        _parsed = result.expenses;
        _skipped = result.skippedLines;
        _sourceName = name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('解析失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
    );
    if (result == null || result.files.single.path == null) return;
    final file = File(result.files.single.path!);
    await _loadText(
      await file.readAsString(),
      result.files.single.name,
    );
  }

  Future<void> _loadSample(String asset, String name) async {
    final text = await rootBundle.loadString(asset);
    await _loadText(text, name);
  }

  Future<void> _confirmImport() async {
    var added = 0;
    var skipped = 0;
    for (final e in _parsed) {
      if (await ExpenseDb.insertIfNew(e)) {
        added++;
      } else {
        skipped++;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('导入完成：新增 $added 笔，跳过重复 $skipped 笔。')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final total = _parsed.fold<double>(0, (s, e) => s + e.amount);
    return Scaffold(
      appBar: AppBar(title: Text(S.t('import_title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '微信 / 支付宝导出方法：\n'
            '微信：我 > 服务 > 钱包 > 账单 > 导出账单（选 CSV）\n'
            '支付宝：我的 > 账单 > 导出账单（选 CSV）\n'
            '微信导出的若是 .xlsx，请用 Excel / WPS 另存为 CSV 再导入。'
            '文件只在本机解析，不上传。',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _pickFile,
                icon: const Icon(Icons.upload_file),
                label: Text(S.t('pick_csv')),
              ),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _loadSample(
                          'assets/sample_bills/wechat_sample.csv',
                          '微信示例账单',
                        ),
                child: Text(S.t('try_wechat_sample')),
              ),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _loadSample(
                          'assets/sample_bills/alipay_sample.csv',
                          '支付宝示例账单',
                        ),
                child: Text(S.t('try_alipay_sample')),
              ),
            ],
          ),
          if (_sourceName.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '$_sourceName：解析出 ${_parsed.length} 笔支出，'
              '合计 ¥${total.toStringAsFixed(2)}，跳过 $_skipped 行（收入 / 退款 / 无法解析）。',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text('请逐条核对分类，点分类可改；确认无误后再点“确认导入”。'),
            ..._parsed.map(
              (e) => Card(
                child: ListTile(
                  title: Text(
                    '${e.merchant}  -¥${e.amount.toStringAsFixed(2)}',
                  ),
                  subtitle: Text(
                    DateFormat('yyyy-MM-dd HH:mm').format(e.date),
                  ),
                  trailing: DropdownButton<ExpenseCategory>(
                    value: e.category,
                    items: ExpenseCategory.values
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(S.category(c)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        final i = _parsed.indexOf(e);
                        _parsed[i] = e.copyWith(category: v);
                      });
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _parsed.isEmpty ? null : _confirmImport,
              child: Text(S.t('confirm_import').fill({'n': _parsed.length})),
            ),
          ],
        ],
      ),
    );
  }
}
