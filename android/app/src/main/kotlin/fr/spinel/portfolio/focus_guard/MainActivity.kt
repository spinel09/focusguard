package fr.spinel.portfolio.focus_guard

import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.os.Process
import android.provider.Settings
import android.util.Base64
import androidx.core.graphics.drawable.toBitmap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar

class MainActivity : FlutterActivity() {
    private val channelName = "focus_guard/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledApps" -> result.success(getInstalledApps())
                "getUsageToday" -> result.success(getUsageToday())
                "hasUsageAccess" -> result.success(hasUsageAccess())
                "openUsageAccessSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }
                "isAccessibilityEnabled" -> result.success(isAccessibilityEnabled())
                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(null)
                }
                "syncRules" -> {
                    val json = call.argument<String>("json") ?: "{}"
                    getSharedPreferences(FocusAccessibilityService.preferencesName, Context.MODE_PRIVATE)
                        .edit().putString(FocusAccessibilityService.rulesKey, json).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getInstalledApps(): List<Map<String, Any>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(intent, 0)
            .mapNotNull { resolveInfo ->
                val packageName = resolveInfo.activityInfo.packageName
                if (packageName == applicationContext.packageName) return@mapNotNull null
                try {
                    val icon = resolveInfo.loadIcon(packageManager).toBitmap(96, 96, Bitmap.Config.ARGB_8888)
                    val stream = ByteArrayOutputStream()
                    icon.compress(Bitmap.CompressFormat.PNG, 90, stream)
                    mapOf(
                        "name" to resolveInfo.loadLabel(packageManager).toString(),
                        "packageName" to packageName,
                        "icon" to Base64.encodeToString(stream.toByteArray(), Base64.NO_WRAP),
                    )
                } catch (_: Exception) {
                    mapOf(
                        "name" to resolveInfo.loadLabel(packageManager).toString(),
                        "packageName" to packageName,
                        "icon" to "",
                    )
                }
            }
            .distinctBy { it["packageName"] }
            .sortedBy { (it["name"] as String).lowercase() }
    }

    private fun getUsageToday(): Map<String, Long> {
        if (!hasUsageAccess()) return emptyMap()
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        return manager.queryAndAggregateUsageStats(calendar.timeInMillis, System.currentTimeMillis())
            .mapValues { it.value.totalTimeInForeground }
    }

    private fun hasUsageAccess(): Boolean {
        val manager = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = manager.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun isAccessibilityEnabled(): Boolean {
        val component = ComponentName(this, FocusAccessibilityService::class.java)
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false
        return enabled.split(':').any { it.equals(component.flattenToString(), ignoreCase = true) }
    }
}
