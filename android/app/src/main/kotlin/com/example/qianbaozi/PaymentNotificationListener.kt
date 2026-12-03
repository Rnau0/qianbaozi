package com.example.qianbaozi

import android.content.Context
import android.content.SharedPreferences
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

/**
 * 支付通知监听（通知自动记账的原生端）。
 *
 * 只在本机工作：收到微信 / 支付宝的支付通知后，用正则在本机解析出
 * 金额和商家，写进本 App 的 SharedPreferences 待处理队列
 * （"qianbaozi_notifications" / "pending"），Dart 侧通过 MethodChannel
 * 读出来，变成“待确认”的支出，用户确认后才正式入库。
 *
 * 不上传通知内容，不读聊天消息：只处理包名为
 * com.tencent.mm（微信）或 com.eg.android.AlipayGphone（支付宝），
 * 且通知文本里必须同时出现“支付 / 付款 / 收款”与金额（¥数字）。
 *
 * 脆弱性（README 里也写了）：微信/支付宝一改通知文案，正则就可能失效
 * 或漏记；通知被划掉、勿扰、应用被杀时也收不到。所以这只是可选的
 * 加分项，不能替代账单导入。
 */
class PaymentNotificationListener : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "qianbaozi_notifications"
        const val KEY_PENDING = "pending"

        // 匹配 ¥12.50 / 12.50元 / 支付12.50元 等写法。
        private val AMOUNT_REGEX =
            Regex("""[¥￥]?\s*(\d{1,7}(?:,\d{3})*(?:\.\d{1,2})?)\s*元""")
        private val AMOUNT_PLAIN_REGEX =
            Regex("""[¥￥]\s*(\d{1,7}(?:,\d{3})*(?:\.\d{1,2})?)""")

        fun parsePayment(text: String): Pair<Double, String>? {
            val lower = text
            if (!lower.contains("支付") && !lower.contains("付款") &&
                !lower.contains("收款") && !lower.contains("到账")
            ) return null
            val amountText = AMOUNT_REGEX.find(text)?.groupValues?.get(1)
                ?: AMOUNT_PLAIN_REGEX.find(text)?.groupValues?.get(1)
                ?: return null
            val amount = amountText.replace(",", "").toDoubleOrNull()
                ?: return null
            if (amount <= 0) return null
            // 商家：取第一行里去掉金额后的主要文字，截断到 20 字。
            val merchant = text.lines()
                .firstOrNull { it.isNotBlank() }
                ?.replace(AMOUNT_REGEX, "")
                ?.replace(AMOUNT_PLAIN_REGEX, "")
                ?.trim()
                ?.take(20)
                ?: "微信/支付宝支付"
            return amount to merchant.ifBlank { "微信/支付宝支付" }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName
        if (pkg != "com.tencent.mm" && pkg != "com.eg.android.AlipayGphone") return
        val extras = sbn.notification.extras
        val title = extras.getCharSequence("android.title")?.toString() ?: ""
        val text = extras.getCharSequence("android.text")?.toString() ?: ""
        val combined = "$title $text".trim()
        val parsed = parsePayment(combined) ?: return
        val (amount, merchant) = parsed
        val prefs: SharedPreferences =
            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val existing = try {
            JSONArray(prefs.getString(KEY_PENDING, "[]") ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        val obj = JSONObject().apply {
            put("amount", amount)
            put("merchant", merchant)
            put("time", sbn.postTime)
            put("source", if (pkg == "com.tencent.mm") "微信支付" else "支付宝")
            put("text", combined.take(100))
        }
        existing.put(obj)
        prefs.edit().putString(KEY_PENDING, existing.toString()).apply()
    }
}
