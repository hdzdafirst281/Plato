package vn.zenithas.plato.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import kotlin.math.min
import kotlin.math.sqrt

open class StreakProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, data: SharedPreferences) {
        if (ids.isEmpty()) return
        val snapshot = runCatching { WidgetCache.resolve(context) }.getOrDefault(org.json.JSONObject())
        val compact = this is CompactProvider
        for (id in ids) {
            val options = manager.getAppWidgetOptions(id)
            val exact = if (Build.VERSION.SDK_INT >= 31) options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES) else null
            val landscape = context.resources.configuration.orientation == android.content.res.Configuration.ORIENTATION_LANDSCAPE
            val sizes = exact?.filter { it.width.isFinite() && it.height.isFinite() && it.width > 0 && it.height > 0 }
                ?.distinct()?.take(8)?.takeIf { it.isNotEmpty() } ?: listOf(SizeF(
                    options.getInt(if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 224).toFloat(),
                    options.getInt(if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, if (compact) 104 else 224).toFloat()))
            val metrics = context.resources.displayMetrics
            val pixels = sizes.sumOf { min(it.width, 1024f).toDouble() * min(it.height, 1024f) * metrics.density * metrics.density }
            val scale = min(1f, sqrt(metrics.widthPixels.toDouble() * metrics.heightPixels / pixels.coerceAtLeast(1.0)).toFloat())
            fun render(size: SizeF): RemoteViews {
                val width = size.width.coerceIn(1f, 1024f)
                val height = size.height.coerceIn(1f, 1024f)
                return runCatching {
                    require(width >= 120 && height >= if (compact) 50 else 110)
                    SnapshotDisplay.views(context, width, height, compact, snapshot, id, scale)
                }.getOrElse { WidgetRenderer.fallback(context, id) }
            }
            val views = if (Build.VERSION.SDK_INT >= 31 && sizes.size > 1) RemoteViews(sizes.associateWith { render(it) }) else render(sizes.first())
            manager.updateAppWidget(id, views)
        }
        WidgetRuntime.schedule(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        onUpdate(context, manager, intArrayOf(id), HomeWidgetPlugin.getData(context))
    }
    override fun onEnabled(context: Context) {
        WidgetRuntime.schedule(context, immediate = true)
    }
    override fun onDeleted(context: Context, ids: IntArray) {
        WidgetRuntime.channel?.invokeMethod("widgetsChanged", null)
        WidgetRuntime.schedule(context)
    }
    override fun onDisabled(context: Context) { WidgetRuntime.schedule(context) }
    override fun onRestored(context: Context, oldWidgetIds: IntArray, newWidgetIds: IntArray) {
        val manager = AppWidgetManager.getInstance(context)
        for (id in newWidgetIds) {
            manager.updateAppWidgetOptions(id, Bundle().apply {
                putBoolean(AppWidgetManager.OPTION_APPWIDGET_RESTORE_COMPLETED, true)
            })
        }
        onUpdate(context, manager, newWidgetIds, HomeWidgetPlugin.getData(context))
        WidgetRuntime.schedule(context, immediate = true)
    }
}
class SquareProvider : StreakProvider()
class CompactProvider : StreakProvider()
