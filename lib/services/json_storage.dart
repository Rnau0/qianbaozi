import 'dart:convert';
import 'dart:io';

import '../db/expense_db.dart';
import '../models/expense.dart';

/// 第三层本地存储：JSON 文件导出 / 导入。
///
/// 课程教训（《软件开发综合实践》第五章错题，原题）：
///   const tasks = [{text: '写作业', done: false}];
///   localStorage.setItem('t', tasks);   // ❌ 直接存对象
///   const back = localStorage.getItem('t'); // 得到 "[object Object]"，数据丢了
///   localStorage.setItem('t', JSON.stringify(tasks)); // ✅ 先序列化再存
///   JSON.parse(localStorage.getItem('t'));            // ✅ 读出来再解析
///
/// 在 Dart / Flutter 里是同一个坑：Expense.toString() 得到的是
/// "Instance of 'Expense'"，存了就丢数据。正确做法永远是：
///   导出：jsonEncode(expenses.map((e) => e.toJson()).toList())
///   导入：(jsonDecode(text) as List).map((j) => Expense.fromJson(j))
/// 本文件只用这两种写法，绝不直接存对象。
class JsonStorage {
  /// 导出全部支出为 JSON 文件。返回写好的文件。
  static Future<File> exportAll(File file) async {
    final expenses = await ExpenseDb.all();
    final payload = {
      'app': 'qianbaozi',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'expenses': expenses.map((e) => e.toJson()).toList(),
    };
    // ✅ 先 jsonEncode 再写文件。
    return file.writeAsString(jsonEncode(payload));
  }

  /// 从 JSON 文本导入。返回 (新增条数, 跳过重复条数)。
  /// 兼容两种格式：本 App 导出的 {expenses: [...]}，以及纯数组 [...]。
  static Future<(int, int)> importFromString(String text) async {
    final decoded = jsonDecode(text);
    final List<dynamic> list;
    if (decoded is Map<String, dynamic>) {
      list = decoded['expenses'] as List<dynamic>;
    } else if (decoded is List<dynamic>) {
      list = decoded;
    } else {
      throw const FormatException('不是有效的账单 JSON：顶层应为对象或数组');
    }
    var added = 0;
    var skipped = 0;
    for (final item in list) {
      final e = Expense.fromJson(item as Map<String, dynamic>);
      final ok = await ExpenseDb.insertIfNew(e);
      if (ok) {
        added++;
      } else {
        skipped++;
      }
    }
    return (added, skipped);
  }

  static Future<(int, int)> importFromFile(File file) async {
    return importFromString(await file.readAsString());
  }
}
