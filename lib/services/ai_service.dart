import '../api/chat_client.dart';
import '../config/settings.dart';
import '../db/expense_db.dart';
import '../models/expense.dart';

/// AI 月报服务。
/// 有 Key：把本月聚合数据（分类合计、Top 支出、与上月对比）发给大模型，
/// 请它用中文写总结 + 省钱建议，存进 ai_reports 表。
/// 无 Key：不伪造 AI 输出，而是用本地数据算一份“本地示例报告”，
/// 明确标注 isAiGenerated = false，界面上也会写“本地示例，未调用 AI”。
class AiService {
  final AppSettings settings;
  AiService(this.settings);

  Future<AiReport> generateMonthlyReport(int year, int month) async {
    final thisMonth = await ExpenseDb.byMonth(year, month);
    final lastMonth = await ExpenseDb.byMonth(
      month == 1 ? year - 1 : year,
      month == 1 ? 12 : month - 1,
    );
    final monthStr =
        '$year-${month.toString().padLeft(2, '0')}';

    final total = thisMonth.fold<double>(0, (s, e) => s + e.amount);
    final lastTotal = lastMonth.fold<double>(0, (s, e) => s + e.amount);
    final byCat = <ExpenseCategory, double>{};
    for (final e in thisMonth) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final sorted = [...thisMonth]..sort((a, b) => b.amount.compareTo(a.amount));
    final top = sorted.take(3).toList();

    if (!settings.hasAiKey) {
      return _localReport(monthStr, total, lastTotal, byCat, top);
    }

    final client = ChatClient(
      baseUrl: settings.aiBaseUrl,
      apiKey: settings.aiApiKey,
      model: settings.aiModel,
    );
    final catLines = byCat.entries
        .map((e) => '- ${e.key.label}：${e.value.toStringAsFixed(2)} 元')
        .toList()
        .join('\n');
    final topLines = top
        .map((e) => '- ${e.merchant} ${e.amount.toStringAsFixed(2)} 元')
        .toList()
        .join('\n');
    final prompt = '''
你是一位大学生理财助手。下面是用户 $monthStr 的消费数据：
本月总支出 ${total.toStringAsFixed(2)} 元，上月 ${lastTotal.toStringAsFixed(2)} 元。
分类合计：
$catLines
本月最大三笔支出：
$topLines
请只返回一个 JSON 对象，不要任何解释文字，字段：
summary（字符串，2-3 句话总结本月消费情况，中文）、
tips（字符串数组，3 条具体可执行的省钱建议，每条一句话）。
''';
    final data = await client.chatJson([
      {'role': 'user', 'content': prompt},
    ]);
    final report = AiReport(
      month: monthStr,
      summary: data['summary'] as String? ?? '本月消费已汇总。',
      tips: (data['tips'] as List<dynamic>?)
              ?.map((t) => t.toString())
              .toList() ??
          [],
      createdAt: DateTime.now(),
      isAiGenerated: true,
    );
    await ExpenseDb.saveReport(report);
    return report;
  }

  AiReport _localReport(
    String monthStr,
    double total,
    double lastTotal,
    Map<ExpenseCategory, double> byCat,
    List<Expense> top,
  ) {
    final diff = total - lastTotal;
    final topCat = byCat.entries.isEmpty
        ? null
        : byCat.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final tips = <String>[
      if (topCat != null)
        '${topCat.key.label}是本月最大头（${topCat.value.toStringAsFixed(2)} 元），下月先从这一项控起。',
      '把“想要”和“需要”分开再买，非必需支出先放进购物车冷静一天。',
      '食堂比外卖便宜不少，外卖次数减半，一个月能省出不少。',
    ];
    final report = AiReport(
      month: monthStr,
      summary: '本地示例报告（未调用 AI）：本月共支出 ${total.toStringAsFixed(2)} 元，'
          '较上月${diff >= 0 ? '多' : '少'} ${diff.abs().toStringAsFixed(2)} 元。'
          '${topCat == null ? '' : '其中${topCat.key.label}占比最高。'}',
      tips: tips,
      createdAt: DateTime.now(),
      isAiGenerated: false,
    );
    return report;
  }
}
