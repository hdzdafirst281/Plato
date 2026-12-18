package vn.zenithas.plato.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import vn.zenithas.plato.MainActivity
import java.util.UUID

object WidgetLaunch {
    private val actions = mapOf("openWorkout" to "vn.zenithas.plato.widget.OPEN_WORKOUT", "startEmptyWorkout" to "vn.zenithas.plato.widget.QUICK_WORKOUT")
    fun pendingIntent(context: Context, id: Int, action: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).setAction(actions.getValue(action))
            .setData(Uri.parse("plato-widget://$action/$id"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun accept(context: Context, intent: Intent): Map<String, Any>? {
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val uri = intent.data ?: return null
        if (uri.scheme != "plato-widget" || uri.query != null || uri.fragment != null || uri.userInfo != null || uri.port != -1) return null
        val action = uri.host ?: return null
        if (actions[action] != intent.action || uri.pathSegments.size != 1) return null
        val id = uri.pathSegments.single().toIntOrNull()?.takeIf { it > 0 } ?: return null
        val info = AppWidgetManager.getInstance(context).getAppWidgetInfo(id) ?: return null
        if (info.provider.packageName != context.packageName || info.provider.className !in listOf(SquareProvider::class.java.name, CompactProvider::class.java.name)) return null
        if (action == "startEmptyWorkout" && info.provider.className != SquareProvider::class.java.name) return null
        val prefs = WidgetRuntime.preferences(context)
        return mapOf("action" to action, "nonce" to UUID.randomUUID().toString(),
            "scope" to (prefs.getString("flutter.home_widget_scope", "") ?: ""),
            "generation" to prefs.getLong("flutter.home_widget_generation", 0))
    }
    fun sanitize(intent: Intent): Intent = if (intent.data?.scheme == "plato-widget") Intent(intent).setData(null) else intent
}
