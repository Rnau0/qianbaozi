import 'package:flutter_test/flutter_test.dart';
import 'package:qianbaozi/models/expense.dart';
import 'package:qianbaozi/services/bill_import.dart';

const _wechatCsv = '''
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态
2026-10-05 12:12:03,商户消费,学校食堂,午餐,支出,18.50,零钱,交易成功
2026-10-06 09:41:22,商户消费,瑞幸咖啡,拿铁,支出,12.00,零钱,交易成功
2026-10-12 10:05:31,转账,妈妈,生活费,收入,1500.00,零钱,交易成功
2026-10-07 18:02:11,商户消费,美团外卖,麻辣烫,支出,26.80,零钱,交易成功
''';

void main() {
  test('微信 CSV：只导入支出成功的记录，收入要跳过', () {
    final result = BillImport.parseCsv(_wechatCsv);
    expect(result.expenses.length, 3);
    expect(result.skippedLines, 1); // 收入那行
    expect(result.expenses.first.merchant, '学校食堂');
    expect(result.expenses.first.amount, 18.5);
    expect(result.expenses.first.category, ExpenseCategory.food);
  });

  test('微信 CSV 带说明行也能找到表头', () {
    const text = '微信支付账单明细\n导出时间：2026-10-31\n$_wechatCsv';
    final result = BillImport.parseCsv(text);
    expect(result.expenses.length, 3);
  });

  test('非账单 CSV 抛错', () {
    expect(
      () => BillImport.parseCsv('a,b,c\n1,2,3\n'),
      throwsFormatException,
    );
  });
}
