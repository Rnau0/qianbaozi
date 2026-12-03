import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qianbaozi/models/expense.dart';

void main() {
  test('JSON 序列化往返：对象必须先 jsonEncode，绝不能 toString() 存', () {
    final e = Expense(
      amount: 18.5,
      category: ExpenseCategory.food,
      merchant: '学校食堂',
      date: DateTime(2026, 10, 5, 12, 12),
    );
    // Dart 里 Expense.toString() 是 "Instance of 'Expense'"，存了就丢数据。
    expect(e.toString(), isNot(contains('学校食堂')));
    final restored = Expense.fromJson(
      jsonDecode(e.toJsonString()) as Map<String, dynamic>,
    );
    expect(restored.merchant, '学校食堂');
    expect(restored.amount, 18.5);
    expect(restored.category, ExpenseCategory.food);
  });

  test('去重键：同一时间+金额+商家算同一笔', () {
    final a = Expense(
      amount: 12,
      category: ExpenseCategory.food,
      merchant: '瑞幸咖啡',
      date: DateTime(2026, 10, 6, 9, 41),
    );
    final b = Expense(
      amount: 12,
      category: ExpenseCategory.food,
      merchant: '瑞幸咖啡',
      date: DateTime(2026, 10, 6, 9, 41),
    );
    expect(a.dedupKey, b.dedupKey);
  });

  test('按商家关键词自动分类', () {
    expect(
      ExpenseCategory.guessByMerchant('学校食堂'),
      ExpenseCategory.food,
    );
    expect(
      ExpenseCategory.guessByMerchant('地铁'),
      ExpenseCategory.transport,
    );
    expect(
      ExpenseCategory.guessByMerchant('文具店'),
      ExpenseCategory.study,
    );
    expect(
      ExpenseCategory.guessByMerchant('某不知名店铺'),
      ExpenseCategory.other,
    );
  });
}
