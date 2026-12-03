import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/settings.dart';
import '../db/expense_db.dart';
import '../models/expense.dart';

/// 统计页：分类占比环形图 + 最近 7 天柱状图 + 月预算进度。
/// 对应课程第六章“数据可视化”（在 Flutter 里用 fl_chart 实现）。
class StatsPage extends StatefulWidget {
  final AppSettings settings;
  const StatsPage({super.key, required this.settings});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  List<Expense> _month = [];
  List<Expense> _all = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final month = await ExpenseDb.byMonth(now.year, now.month);
    final all = await ExpenseDb.all();
    if (!mounted) return;
    setState(() {
      _month = month.where((e) => e.confirmed).toList();
      _all = all.where((e) => e.confirmed).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final total = _month.fold<double>(0, (s, e) => s + e.amount);
    final byCat = <ExpenseCategory, double>{};
    for (final e in _month) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final budget = widget.settings.monthlyBudget;
    final ratio = budget > 0 ? (total / budget).clamp(0.0, 1.0) : 0.0;

    // 最近 7 天每天合计。
    final days = List<DateTime>.generate(
      7,
      (i) => DateTime(now.year, now.month, now.day - 6 + i),
    );
    final daily = days.map((d) {
      return _all
          .where(
            (e) =>
                e.date.year == d.year &&
                e.date.month == d.month &&
                e.date.day == d.day,
          )
          .fold<double>(0, (s, e) => s + e.amount);
    }).toList();
    final maxDaily = daily.fold<double>(0, (m, v) => v > m ? v : m);

    return Scaffold(
      appBar: AppBar(title: const Text('统计分析')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${now.year}年${now.month}月总支出 ¥${total.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: ratio),
                    Text(
                      '月预算 ¥${budget.toStringAsFixed(0)} · 已用 ${(ratio * 100).toStringAsFixed(0)}% · '
                      '剩余 ¥${(budget - total).clamp(0, double.infinity).toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '分类占比',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(
                      height: 220,
                      child: byCat.isEmpty
                          ? const Center(child: Text('本月暂无支出'))
                          : PieChart(
                              PieChartData(
                                sections: byCat.entries.map((e) {
                                  final pct = total > 0
                                      ? e.value / total * 100
                                      : 0.0;
                                  return PieChartSectionData(
                                    value: e.value,
                                    title:
                                        '${e.key.label}\n${pct.toStringAsFixed(0)}%',
                                    color: Color(e.key.colorValue),
                                    radius: 64,
                                    titleStyle: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                    ),
                    ...byCat.entries.map(
                      (e) => Text(
                        '${e.key.label}：¥${e.value.toStringAsFixed(2)}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '最近 7 天支出',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(
                      height: 200,
                      child: BarChart(
                        BarChartData(
                          maxY: maxDaily <= 0 ? 10 : maxDaily * 1.2,
                          barGroups: List.generate(7, (i) {
                            return BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: daily[i],
                                  color: Colors.teal,
                                  width: 18,
                                ),
                              ],
                            );
                          }),
                          titlesData: FlTitlesData(
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (v, _) {
                                  final i = v.toInt();
                                  if (i < 0 || i >= days.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Text(
                                    DateFormat('MM-dd').format(days[i]),
                                    style: const TextStyle(fontSize: 10),
                                  );
                                },
                              ),
                            ),
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
