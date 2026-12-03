import 'package:flutter/services.dart';

import '../db/expense_db.dart';
import '../models/expense.dart';

/// 通知自动记账的 Dart 侧桥接。
///
/// 原理：Android 的 NotificationListenerService（原生 Kotlin，
/// android/app/src/main/kotlin/com/example/qianbaozi/
/// PaymentNotificationListener.kt）收到微信 / 支付宝的支付通知后，
/// 在本机解析出金额和商家，先写进 Android 端 SharedPreferences 的
/// 待处理队列；Dart 通过 MethodChannel 读出来，变成“待确认”的支出
/// （confirmed = false），用户在首页确认 / 修改 / 删除后才正式入库。
///
/// 隐私：解析只在本机做，通知内容不上传到任何服务器；开关默认关闭，
/// 只有用户在设置页打开并在系统设置里授权“通知读取权限”后才工作。
class NotificationBridge {
  static const MethodChannel _channel =
      MethodChannel('qianbaozi/notification');

  /// 系统是否已授权本 App 读取通知。
  static Future<bool> isListenerEnabled() async {
    try {
      final v = await _channel.invokeMethod<bool>('isListenerEnabled');
      return v ?? false;
    } on MissingPluginException {
      return false; // 非 Android / 未安装原生端时返回 false，不崩溃。
    } catch (_) {
      return false;
    }
  }

  /// 打开系统“通知读取权限”设置页（ACTION_NOTIFICATION_LISTENER_SETTINGS）。
  static Future<void> openListenerSettings() async {
    try {
      await _channel.invokeMethod<void>('openListenerSettings');
    } on MissingPluginException {
      // 非 Android 环境：忽略。
    }
  }

  /// 从原生端取回待处理的支付通知，并转成待确认支出。
  /// 返回新抓到的条数。重复的按 dedupKey 去重（ExpenseDb 唯一索引）。
  static Future<int> syncPendingPayments() async {
    List<dynamic> raw;
    try {
      raw = await _channel.invokeMethod<List<dynamic>>('getPendingPayments') ??
          [];
    } on MissingPluginException {
      return 0;
    } catch (_) {
      return 0;
    }
    var added = 0;
    for (final item in raw) {
      try {
        final m = Map<String, dynamic>.from(item as Map);
        final amount = (m['amount'] as num?)?.toDouble();
        if (amount == null || amount <= 0) continue;
        final merchant = (m['merchant'] as String?)?.trim() ?? '微信/支付宝支付';
        final millis = (m['time'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        final e = Expense(
          amount: amount,
          category: ExpenseCategory.guessByMerchant(merchant),
          merchant: merchant,
          date: DateTime.fromMillisecondsSinceEpoch(millis),
          note: '通知自动记账：${m['source'] as String? ?? ''}',
          source: ExpenseSource.notification,
          confirmed: false, // 待用户确认，不直接当正式账。
        );
        if (await ExpenseDb.insertIfNew(e)) added++;
      } catch (_) {
        continue;
      }
    }
    // 取完后清空原生端队列，避免重复抓取。
    try {
      await _channel.invokeMethod<void>('clearPendingPayments');
    } catch (_) {}
    return added;
  }
}
