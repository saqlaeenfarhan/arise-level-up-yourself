package com.arise.arise

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews

class AriseWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "arise_widget_prefs"

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, AriseWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateSingleWidget(context, manager, id)
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val playerName = prefs.getString("playerName", "Player") ?: "Player"
            val playerLevel = prefs.getInt("playerLevel", 1)
            val playerRank = prefs.getString("playerRank", "E-RANK") ?: "E-RANK"
            val consistency = prefs.getInt("overallConsistencyPercent", 100)
            val completedToday = prefs.getInt("completedToday", 0)
            val totalToday = prefs.getInt("totalScheduledToday", 0)
            val failedCount = prefs.getInt("failedCount", 0)
            val isFrozen = prefs.getBoolean("isFrozenToday", false)
            val isMonarch = prefs.getBoolean("isMonarchTheme", false)

            val views = RemoteViews(context.packageName, R.layout.arise_widget_layout)

            val primaryColor = Color.parseColor(if (isMonarch) "#C084FC" else "#00E5FF")
            views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (isMonarch) R.drawable.arise_widget_bg_monarch else R.drawable.arise_widget_bg
            )
            views.setTextViewText(R.id.widget_brand, "ARISE • ${playerName.uppercase()}")
            views.setTextColor(R.id.widget_brand, primaryColor)
            views.setTextViewText(R.id.widget_rank, "$playerRank • LV.$playerLevel")
            views.setTextViewText(R.id.widget_consistency, "$consistency%")
            views.setTextColor(R.id.widget_consistency, primaryColor)
            views.setTextViewText(R.id.widget_quests, "$completedToday / $totalToday")

            val statusText: String
            val statusColor: Int
            when {
                failedCount > 0 -> {
                    statusText = "[ ! ] $failedCount QUEST${if (failedCount == 1) "" else "S"} FAILED — PENALTY ZONE"
                    statusColor = Color.parseColor("#FF6B8B")
                }
                isFrozen -> {
                    statusText = "FREEZE MODE ACTIVE • PROTECTED"
                    statusColor = Color.parseColor("#7DD3FC")
                }
                totalToday > 0 && completedToday >= totalToday -> {
                    statusText = "ALL DAILY QUESTS CLEARED"
                    statusColor = Color.parseColor("#00F5A0")
                }
                totalToday > 0 -> {
                    val remaining = totalToday - completedToday
                    statusText = "$remaining QUEST${if (remaining == 1) "" else "S"} REMAINING TODAY"
                    statusColor = primaryColor
                }
                else -> {
                    statusText = "SYSTEM ONLINE • TAP TO OPEN"
                    statusColor = Color.parseColor("#00F5A0")
                }
            }
            views.setTextViewText(R.id.widget_status, statusText)
            views.setTextColor(R.id.widget_status, statusColor)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            manager.updateAppWidget(appWidgetId, views)
        }
    }
}
