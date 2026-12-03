package com.example.qianbaozi

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

/**
 * MethodChannel "qianbaozi/notification" 的原生端：
 *  - isListenerEnabled：系统是否已授权本 App 读取通知。
 *  - openListenerSettings：打开系统“通知读取权限”设置页。
 *  - getPendingPayments：读出 PaymentNotificationListener 攒下的待处理支付。
 *  - clearPendingPayments：清空待处理队列（Dart 取完后调用，避免重复）。
 */
class MainActivity : FlutterActivity() {
    private val channelName = "qianbaozi/notification"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isListenerEnabled" -> result.success(isListenerEnabled())
                "openListenerSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS),
                    )
                    result.success(null)
                }
                "getPendingPayments" -> result.success(getPendingPayments())
                "clearPendingPayments" -> {
                    getSharedPreferences(
                        PaymentNotificationListener.PREFS_NAME,
                        Context.MODE_PRIVATE,
                    ).edit()
                        .putString(PaymentNotificationListener.KEY_PENDING, "[]")
                        .apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isListenerEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val me = ComponentName(this, PaymentNotificationListener::class.java)
        return enabled.contains(me.flattenToString())
    }

    private fun getPendingPayments(): List<Map<String, Any>> {
        val prefs = getSharedPreferences(
            PaymentNotificationListener.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val raw = prefs.getString(PaymentNotificationListener.KEY_PENDING, "[]")
            ?: "[]"
        val out = mutableListOf<Map<String, Any>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    mapOf(
                        "amount" to o.optDouble("amount"),
                        "merchant" to o.optString("merchant"),
                        "time" to o.optLong("time"),
                        "source" to o.optString("source"),
                    ),
                )
            }
        } catch (_: Exception) {
            // 解析失败返回空列表，不崩溃。
        }
        return out
    }
}
