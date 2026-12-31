package com.example.qianbaozi

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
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
        // App 内更新通道：读本机版本、调系统安装器装下载好的 APK、打开网页。
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "qianbaozi/update",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVersion" -> {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    val code = if (Build.VERSION.SDK_INT >= 28) {
                        info.longVersionCode
                    } else {
                        @Suppress("DEPRECATION") info.versionCode.toLong()
                    }
                    result.success(
                        mapOf(
                            "versionName" to (info.versionName ?: ""),
                            "versionCode" to code,
                        ),
                    )
                }
                "installApk" -> {
                    val path = call.argument<String>("path") ?: ""
                    val file = File(path)
                    val uri = FileProvider.getUriForFile(
                        this, "$packageName.fileprovider", file,
                    )
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(
                            uri, "application/vnd.android.package-archive",
                        )
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(null)
                }
                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    startActivity(
                        Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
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
