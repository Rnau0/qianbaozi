import 'dart:convert';

/// 支出分类。中文标签 + 展示颜色（用色值，不依赖具体图标库）。
enum ExpenseCategory {
  food('餐饮', 0xFFEA7A2E),
  transport('交通', 0xFF0D9488),
  study('学习', 0xFF3B82F6),
  entertainment('娱乐', 0xFF8B5CF6),
  other('其他', 0xFF64748B);

  const ExpenseCategory(this.label, this.colorValue);
  final String label;
  final int colorValue;

  static ExpenseCategory fromLabel(String label) {
    return ExpenseCategory.values.firstWhere(
      (c) => c.label == label,
      orElse: () => ExpenseCategory.other,
    );
  }

  /// 按商家关键词自动分类（账单导入用）。关键词命中即分类，未命中为“其他”，
  /// 用户可在导入预览里逐条改。
  static ExpenseCategory guessByMerchant(String merchant) {
    const foodKeys = [
      '食堂', '咖啡', '奶茶', '外卖', '美团', '饿了么', '餐厅', '肯德基',
      '麦当劳', '瑞幸', '蜜雪', '喜茶', '面包', '超市', '便利店', '水果',
    ];
    const transportKeys = [
      '地铁', '公交', '打车', '滴滴', '高德', '单车', '火车', '机票',
      '加油', '停车', '哈啰',
    ];
    const studyKeys = [
      '文具', '书店', '教材', '打印', '复印', '图书馆', '课程', '知网',
      '淘宝教育', '京东图书', '考试', '培训',
    ];
    const entertainmentKeys = [
      '电影', '游戏', 'KTV', '网吧', '演唱会', '剧本杀', '密室', '健身',
      '腾讯视频', '爱奇艺', '哔哩哔哩',
    ];
    if (foodKeys.any(merchant.contains)) return ExpenseCategory.food;
    if (transportKeys.any(merchant.contains)) return ExpenseCategory.transport;
    if (studyKeys.any(merchant.contains)) return ExpenseCategory.study;
    if (entertainmentKeys.any(merchant.contains)) {
      return ExpenseCategory.entertainment;
    }
    return ExpenseCategory.other;
  }
}

/// 支出来源：manual 手动 / import 账单导入 / notification 通知自动记账 / ocr 票据识别。
enum ExpenseSource { manual, import, notification, ocr }

/// 一笔支出。对应课程错题里的数据模型：
///   const tasks = [{text: '写作业', done: false}]
/// 只不过这里是账单：{amount, category, merchant, date, note}。
class Expense {
  final int? id;
  final double amount;
  final ExpenseCategory category;
  final String merchant;
  final DateTime date;
  final String note;

  /// pending = 通知自动记账抓到的、待用户确认的；confirmed = 已确认入库。
  final ExpenseSource source;
  final bool confirmed;

  const Expense({
    this.id,
    required this.amount,
    required this.category,
    required this.merchant,
    required this.date,
    this.note = '',
    this.source = ExpenseSource.manual,
    this.confirmed = true,
  });

  Expense copyWith({
    int? id,
    double? amount,
    ExpenseCategory? category,
    String? merchant,
    DateTime? date,
    String? note,
    ExpenseSource? source,
    bool? confirmed,
  }) {
    return Expense(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      merchant: merchant ?? this.merchant,
      date: date ?? this.date,
      note: note ?? this.note,
      source: source ?? this.source,
      confirmed: confirmed ?? this.confirmed,
    );
  }

  // ---------- JSON 序列化（第三层本地存储的核心） ----------
  // 关键教训（课程 localStorage 错题）：对象不能直接 toString() 存，
  // 必须先 jsonEncode 再存，读出来再 jsonDecode。
  // 在 Dart 里也一样：Expense.toString() 得到的是 "Instance of 'Expense'"，
  // 存了就丢数据。正确做法永远是 toJson / fromJson。
  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'category': category.label,
        'merchant': merchant,
        'date': date.millisecondsSinceEpoch,
        'note': note,
        'source': source.name,
        'confirmed': confirmed,
      };

  factory Expense.fromJson(Map<String, dynamic> json) {
    return Expense(
      id: json['id'] as int?,
      amount: (json['amount'] as num).toDouble(),
      category: ExpenseCategory.fromLabel(json['category'] as String? ?? '其他'),
      merchant: json['merchant'] as String? ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(
        (json['date'] as num).toInt(),
      ),
      note: json['note'] as String? ?? '',
      source: ExpenseSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => ExpenseSource.manual,
      ),
      confirmed: json['confirmed'] as bool? ?? true,
    );
  }

  /// 导出用的单条 JSON 字符串；导入时用 Expense.fromJson(jsonDecode(s))。
  String toJsonString() => jsonEncode(toJson());

  /// 去重键：时间（到分钟）+ 金额 + 商家。账单导入时用它判重。
  String get dedupKey {
    final t = date;
    final stamp =
        '${t.year}-${t.month}-${t.day} ${t.hour}:${t.minute}';
    return '$stamp|${amount.toStringAsFixed(2)}|$merchant';
  }
}

/// AI 月报（存在 sqflite 的 ai_reports 表）。
class AiReport {
  final int? id;
  final String month; // 如 "2026-10"
  final String summary;
  final List<String> tips;
  final DateTime createdAt;
  final bool isAiGenerated; // false = 无 Key 时的本地示例报告

  const AiReport({
    this.id,
    required this.month,
    required this.summary,
    required this.tips,
    required this.createdAt,
    required this.isAiGenerated,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'month': month,
        'summary': summary,
        'tips': jsonEncode(tips),
        'createdAt': createdAt.millisecondsSinceEpoch,
        'isAiGenerated': isAiGenerated ? 1 : 0,
      };

  factory AiReport.fromMap(Map<String, dynamic> map) {
    return AiReport(
      id: map['id'] as int?,
      month: map['month'] as String,
      summary: map['summary'] as String,
      tips: List<String>.from(
        jsonDecode(map['tips'] as String) as List<dynamic>,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['createdAt'] as int,
      ),
      isAiGenerated: (map['isAiGenerated'] as int) == 1,
    );
  }
}
