import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/settings.dart';
import '../db/expense_db.dart';
import '../i18n/strings.dart';
import '../models/expense.dart';
import '../services/ai_service.dart';

/// AI 月报页：点“生成本月报告”，有 Key 就调大模型写总结 + 省钱建议；
/// 无 Key 就用本地数据算一份示例报告，并明确标注“本地示例，未调用 AI”，
/// 绝不把本地算的说成是 AI 生成的。
class AiReportPage extends StatefulWidget {
  final AppSettings settings;
  const AiReportPage({super.key, required this.settings});

  @override
  State<AiReportPage> createState() => _AiReportPageState();
}

class _AiReportPageState extends State<AiReportPage> {
  AiReport? _latest;
  List<AiReport> _history = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final month =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final latest = await ExpenseDb.latestReportForMonth(month);
    final history = await ExpenseDb.reports();
    if (!mounted) return;
    setState(() {
      _latest = latest;
      _history = history;
    });
  }

  Future<void> _generate() async {
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final report = await AiService(
        widget.settings,
      ).generateMonthlyReport(now.year, now.month);
      // 本地示例报告不入库为 AI 报告，但也展示；AI 报告已在服务里入库。
      if (!report.isAiGenerated) {
        await ExpenseDb.saveReport(report);
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              report.isAiGenerated
                  ? 'AI 月报已生成。'
                  : '已生成本地示例报告：未填 API Key，未调用 AI。',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('生成失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _latest;
    return Scaffold(
      appBar: AppBar(title: Text(S.t('ai_title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.settings.hasAiKey ? S.t('ai_has_key') : S.t('ai_no_key'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _generate,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_busy ? S.t('ai_generating') : S.t('ai_generate')),
          ),
          if (r != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          S.t('ai_report_title').fill({'month': r.month}),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(
                            r.isAiGenerated ? S.t('ai_generated') : S.t('ai_local'),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      DateFormat(
                        'yyyy-MM-dd HH:mm',
                      ).format(r.createdAt),
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Text(r.summary),
                    const SizedBox(height: 12),
                    Text(
                      S.t('ai_tips'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    ...r.tips.map((t) => ListTile(
                          leading: const Icon(Icons.lightbulb),
                          title: Text(t),
                          dense: true,
                        )),
                  ],
                ),
              ),
            ),
          ],
          if (_history.length > 1) ...[
            const SizedBox(height: 16),
            Text(S.t('ai_history'), style: Theme.of(context).textTheme.titleMedium),
            ..._history.skip(1).map(
                  (h) => ListTile(
                    title: Text('${h.month} · ${h.isAiGenerated ? 'AI' : '本地示例'}'),
                    subtitle: Text(
                      h.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
