package fr.spinel.portfolio.focus_guard

import android.accessibilityservice.AccessibilityService
import android.app.usage.UsageStatsManager
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

class FocusAccessibilityService : AccessibilityService() {
    companion object {
        const val preferencesName = "focus_guard_native"
        const val rulesKey = "rules_json"
    }

    private val handler = Handler(Looper.getMainLooper())
    private var overlay: View? = null
    private var blockedTarget: String? = null
    private var lastCheck = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val now = System.currentTimeMillis()
        if (now - lastCheck < 180) return
        lastCheck = now
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ evaluateCurrentScreen(event?.packageName?.toString()) }, 120)
    }

    override fun onInterrupt() = removeOverlay()

    override fun onDestroy() {
        removeOverlay()
        super.onDestroy()
    }

    private fun evaluateCurrentScreen(eventPackage: String?) {
        val packageName = eventPackage ?: rootInActiveWindow?.packageName?.toString() ?: return
        if (packageName == applicationContext.packageName) {
            // The blocking overlay itself emits accessibility events. Keep it
            // visible until the user presses its back button or leaves via the
            // system navigation.
            if (overlay != null) return
            removeOverlay()
            return
        }
        if (isSystemPackage(packageName)) {
            removeOverlay()
            return
        }
        val raw = getSharedPreferences(preferencesName, Context.MODE_PRIVATE).getString(rulesKey, "{}") ?: "{}"
        val config = try { JSONObject(raw) } catch (_: Exception) { JSONObject() }
        if (!config.optBoolean("enabled", true)) {
            removeOverlay()
            return
        }

        val apps = config.optJSONArray("apps") ?: JSONArray()
        for (index in 0 until apps.length()) {
            val rule = apps.optJSONObject(index) ?: continue
            if (rule.optString("packageName") == packageName && shouldBlock(rule, packageName)) {
                showOverlay(
                    packageName,
                    rule.optString("name", "Application bloquée"),
                    rule.optString("message", "Ce moment est réservé à ce qui compte vraiment."),
                )
                return
            }
        }

        if (isBrowser(packageName)) {
            val detected = detectBlockedWebsite(config.optJSONArray("websites") ?: JSONArray())
            if (detected != null) {
                showOverlay(packageName, detected, "Ce site fait partie de ta liste de concentration.")
                return
            }
        }
        removeOverlay()
    }

    private fun shouldBlock(rule: JSONObject, packageName: String): Boolean {
        val calendar = Calendar.getInstance()
        val isoDay = when (calendar.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> 1
            Calendar.TUESDAY -> 2
            Calendar.WEDNESDAY -> 3
            Calendar.THURSDAY -> 4
            Calendar.FRIDAY -> 5
            Calendar.SATURDAY -> 6
            else -> 7
        }
        val days = rule.optJSONArray("days") ?: JSONArray()
        val dayEnabled = (0 until days.length()).any { days.optInt(it) == isoDay }
        val minutesNow = calendar.get(Calendar.HOUR_OF_DAY) * 60 + calendar.get(Calendar.MINUTE)
        val start = rule.optInt("startMinutes", 0)
        val end = rule.optInt("endMinutes", 1439)
        val inSchedule = if (start <= end) minutesNow in start..end else minutesNow >= start || minutesNow <= end
        val scheduleBlocks = rule.optBoolean("scheduleEnabled", true) && dayEnabled && inSchedule

        val limit = rule.optInt("dailyLimitMinutes", 0)
        val limitBlocks = rule.optBoolean("limitEnabled", false) && limit > 0 && usageMinutes(packageName) >= limit
        return scheduleBlocks || limitBlocks
    }

    private fun usageMinutes(packageName: String): Long {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val usage = manager.queryAndAggregateUsageStats(calendar.timeInMillis, System.currentTimeMillis())
        return (usage[packageName]?.totalTimeInForeground ?: 0L) / 60000L
    }

    private fun detectBlockedWebsite(websites: JSONArray): String? {
        val domains = (0 until websites.length()).map { websites.optString(it).lowercase() }.filter { it.isNotBlank() }
        if (domains.isEmpty()) return null
        val texts = mutableListOf<String>()
        collectUrlFields(rootInActiveWindow, texts, 0)
        return domains.firstOrNull { domain -> texts.any { text -> text.contains(domain) } }
    }

    private fun collectUrlFields(node: AccessibilityNodeInfo?, output: MutableList<String>, depth: Int) {
        if (node == null || depth > 12) return
        val id = node.viewIdResourceName?.lowercase() ?: ""
        if (node.isEditable || id.contains("url_bar") || id.contains("address")) {
            node.text?.toString()?.lowercase()?.let(output::add)
            node.contentDescription?.toString()?.lowercase()?.let(output::add)
        }
        for (index in 0 until node.childCount) collectUrlFields(node.getChild(index), output, depth + 1)
    }

    private fun showOverlay(packageName: String, title: String, message: String) {
        if (overlay != null && blockedTarget == "$packageName:$title") return
        removeOverlay()
        blockedTarget = "$packageName:$title"

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(64, 64, 64, 64)
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.rgb(8, 12, 24), Color.rgb(30, 20, 65)),
            )
        }
        val icon = ImageView(this).apply {
            try { setImageDrawable(packageManager.getApplicationIcon(packageName)) } catch (_: Exception) {
                setImageResource(android.R.drawable.ic_lock_lock)
            }
        }
        root.addView(icon, LinearLayout.LayoutParams(150, 150).apply { bottomMargin = 36 })
        root.addView(TextView(this).apply {
            text = "PAUSE NUMÉRIQUE"
            textSize = 13f
            setTextColor(Color.rgb(167, 139, 250))
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            letterSpacing = .12f
        })
        root.addView(TextView(this).apply {
            text = title
            textSize = 28f
            setTextColor(Color.WHITE)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 20, 0, 16)
        })
        root.addView(TextView(this).apply {
            text = message
            textSize = 17f
            setTextColor(Color.rgb(203, 213, 225))
            gravity = Gravity.CENTER
            setPadding(20, 0, 20, 38)
        })
        root.addView(Button(this).apply {
            text = "REVENIR EN ARRIÈRE"
            textSize = 14f
            setTextColor(Color.WHITE)
            backgroundTintList = android.content.res.ColorStateList.valueOf(Color.rgb(124, 58, 237))
            setOnClickListener {
                performGlobalAction(GLOBAL_ACTION_BACK)
                handler.postDelayed({ removeOverlay() }, 250)
            }
        }, LinearLayout.LayoutParams(-1, 140))

        val parameters = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        )
        (getSystemService(WINDOW_SERVICE) as WindowManager).addView(root, parameters)
        overlay = root
    }

    private fun removeOverlay() {
        overlay?.let {
            try { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) } catch (_: Exception) { }
        }
        overlay = null
        blockedTarget = null
    }

    private fun isBrowser(packageName: String) = listOf(
        "com.android.chrome", "org.mozilla.firefox", "com.microsoft.emmx",
        "com.brave.browser", "com.opera.browser", "com.sec.android.app.sbrowser",
    ).contains(packageName)

    private fun isSystemPackage(packageName: String) = packageName == "com.android.systemui" ||
        packageName.contains("launcher") || packageName == "com.google.android.apps.nexuslauncher" ||
        packageName == "com.android.settings"
}
