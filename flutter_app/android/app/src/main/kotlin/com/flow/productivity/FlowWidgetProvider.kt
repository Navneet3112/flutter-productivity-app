package com.flow.productivity

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home screen widget provider for Flow.
 * Renders three sizes based on the widget cell count and pulls data written
 * by the Flutter side via the `home_widget` package.
 */
class FlowWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: android.content.SharedPreferences
    ) {
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.flow_widget)

            val today = widgetData.getInt("today_done", 0)
            val remaining = widgetData.getInt("today_remaining", 0)
            val streak = widgetData.getInt("current_streak", 0)
            val nextTask = widgetData.getString("next_task", "No tasks for today")
            val quote = widgetData.getString("quote", "Small steps every day.")

            views.setTextViewText(R.id.tv_done, today.toString())
            views.setTextViewText(R.id.tv_remaining, "$remaining left")
            views.setTextViewText(R.id.tv_streak, "🔥 $streak day streak")
            views.setTextViewText(R.id.tv_next, nextTask)
            views.setTextViewText(R.id.tv_quote, quote)

            // Tap on widget body -> open Flow
            val openApp = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java
            )
            views.setOnClickPendingIntent(R.id.widget_root, openApp)

            // Quick add button -> open task editor deeplink
            val addIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("flow://task/new")
            )
            views.setOnClickPendingIntent(R.id.btn_add, addIntent)

            // Refresh button -> background callback
            val refreshIntent = HomeWidgetBackgroundIntent.getBroadcast(
                context,
                Uri.parse("flow://refresh")
            )
            views.setOnClickPendingIntent(R.id.btn_refresh, refreshIntent)

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
