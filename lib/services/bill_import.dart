import 'package:csv/csv.dart';

import '../models/expense.dart';

/// 微信 / 支付宝账单文件导入。
///
/// 背景：微信支付、支付宝不对个人第三方 App 开放账单接口，任何声称能
/// “直连同步”的做法都要交账号密码去爬，是违规且不安全的。本 App 不这么做，
/// 而是解析用户自己从微信 / 支付宝里导出的账单文件（CSV）——数据只在
/// 本机解析入库，不上传。
///
/// 导出方法（也写在 README 里）：
///   微信：我 > 服务 > 钱包 > 账单 > 导出账单（选 CSV）
///   支付宝：我的 > 账单 > 导出账单（选 CSV）
/// 微信导出的常常是 .xlsx；本 App 先支持 CSV，若用户拿到的是 xlsx，
/// 请在微信导出时选 CSV，或用 WPS/Excel 另存为 CSV 再导入。
///
/// 支持的列（按表头名字匹配，顺序不限）：
///   微信：交易时间 / 交易对方 / 商品 / 收/支 / 金额(元) / 当前状态
///   支付宝：交易时间 / 交易对方 / 商品说明 / 收/支 / 金额 / 交易状态
///   本 App 导出格式：date / amount / category / merchant / note / source
class BillImport {
  /// 解析 CSV 文本，返回待确认的支出列表（只含支出、交易成功的记录）。
  /// 解析失败的行会被跳过并计入 skippedLines，调用方可展示给用户。
  static ({List<Expense> expenses, int skippedLines}) parseCsv(String text) {
    final rows = const CsvToListConverter(
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(text);
    if (rows.isEmpty) return (expenses: [], skippedLines: 0);

    // 找到表头行：包含“交易时间”或“date”的那一行（微信导出文件前面常有几行说明）。
    var headerIndex = -1;
    for (var i = 0; i < rows.length && i < 10; i++) {
      final cells = rows[i].map((c) => c.toString()).toList();
      if (cells.any((c) => c.contains('交易时间') || c == 'date')) {
        headerIndex = i;
        break;
      }
    }
    if (headerIndex < 0) {
      throw const FormatException('找不到表头：请确认是微信/支付宝导出的账单 CSV');
    }
    final header = rows[headerIndex].map((c) => c.toString().trim()).toList();
    int col(String name) => header.indexOf(name);

    final timeCol = col('交易时间') >= 0 ? col('交易时间') : col('date');
    final merchantCol = col('交易对方') >= 0
        ? col('交易对方')
        : (col('merchant') >= 0 ? col('merchant') : col('商品说明'));
    final goodsCol = col('商品') >= 0 ? col('商品') : col('商品说明');
    final ioCol = col('收/支') >= 0 ? col('收/支') : -1;
    final amountCol = col('金额(元)') >= 0
        ? col('金额(元)')
        : (col('金额') >= 0 ? col('金额') : col('amount'));
    final statusCol = col('当前状态') >= 0
        ? col('当前状态')
        : (col('交易状态') >= 0 ? col('交易状态') : -1);
    final categoryCol = col('category');
    final noteCol = col('note') >= 0 ? col('note') : goodsCol;

    if (timeCol < 0 || amountCol < 0) {
      throw const FormatException('表头缺少“交易时间”或“金额”列');
    }

    final expenses = <Expense>[];
    var skipped = 0;
    for (var i = headerIndex + 1; i < rows.length; i++) {
      final row = rows[i];
      try {
        if (row.length <= timeCol || row.length <= amountCol) {
          skipped++;
          continue;
        }
        // 只导入支出。
        if (ioCol >= 0 && row.length > ioCol) {
          final io = row[ioCol].toString().trim();
          if (io.isNotEmpty && io != '支出') {
            skipped++;
            continue;
          }
        }
        // 只导入交易成功的。
        if (statusCol >= 0 && row.length > statusCol) {
          final status = row[statusCol].toString().trim();
          if (status.isNotEmpty &&
              status != '交易成功' &&
              status != '支付成功') {
            skipped++;
            continue;
          }
        }
        final date = _parseDate(row[timeCol].toString().trim());
        final amount = _parseAmount(row[amountCol].toString());
        if (date == null || amount == null || amount <= 0) {
          skipped++;
          continue;
        }
        final merchant = merchantCol >= 0 && row.length > merchantCol
            ? row[merchantCol].toString().trim()
            : '';
        final goods = goodsCol >= 0 && row.length > goodsCol
            ? row[goodsCol].toString().trim()
            : '';
        final note = noteCol >= 0 && row.length > noteCol
            ? row[noteCol].toString().trim()
            : goods;
        final category = categoryCol >= 0 && row.length > categoryCol
            ? ExpenseCategory.fromLabel(row[categoryCol].toString().trim())
            : ExpenseCategory.guessByMerchant('$merchant$goods');
        expenses.add(Expense(
          amount: amount,
          category: category,
          merchant: merchant.isEmpty ? goods : merchant,
          date: date,
          note: note,
          source: ExpenseSource.import,
        ));
      } catch (_) {
        skipped++;
      }
    }
    return (expenses: expenses, skippedLines: skipped);
  }

  static double? _parseAmount(String raw) {
    var s = raw.trim().replaceAll('¥', '').replaceAll('￥', '');
    s = s.replaceAll(',', '').replaceAll(' ', '');
    // 微信 CSV 里支出金额常写作 -12.50 或带括号；统一取绝对值。
    s = s.replaceAll('(', '').replaceAll(')', '');
    return double.tryParse(s)?.abs();
  }

  static DateTime? _parseDate(String raw) {
    // 2026-10-15 12:30:00 / 2026/10/15 12:30 / 2026-10-15
    var s = raw.trim().replaceAll('/', '-');
    try {
      return DateTime.parse(s);
    } catch (_) {
      try {
        return DateTime.parse('${s.split(' ').first}T00:00:00');
      } catch (_) {
        return null;
      }
    }
  }
}
