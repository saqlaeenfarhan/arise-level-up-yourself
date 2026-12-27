package com.arise.arise

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.arise.arise/widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateWidget") {
                val args = call.arguments as? Map<*, *>
                if (args != null) {
                    val prefs = applicationContext.getSharedPreferences(
                        AriseWidgetProvider.PREFS_NAME,
                        Context.MODE_PRIVATE
                    )
                    prefs.edit().apply {
                        putString("playerName", args["playerName"] as? String ?: "Player")
                        putInt("playerLevel", (args["playerLevel"] as? Number)?.toInt() ?: 1)
                        putString("playerRank", args["playerRank"] as? String ?: "E-RANK")
                        putInt(
                            "overallConsistencyPercent",
                            (args["overallConsistencyPercent"] as? Number)?.toInt() ?: 100
                        )
                        putInt("completedToday", (args["completedToday"] as? Number)?.toInt() ?: 0)
                        putInt(
                            "totalScheduledToday",
                            (args["totalScheduledToday"] as? Number)?.toInt() ?: 0
                        )
                        putInt("failedCount", (args["failedCount"] as? Number)?.toInt() ?: 0)
                        putBoolean("isFrozenToday", args["isFrozenToday"] as? Boolean ?: false)
                        putBoolean("isMonarchTheme", args["isMonarchTheme"] as? Boolean ?: false)
                        apply()
                    }
                    AriseWidgetProvider.updateAllWidgets(applicationContext)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
