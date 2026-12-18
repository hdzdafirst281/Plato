package vn.zenithas.plato.widgets

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import org.json.JSONArray

/** Test launcher counterpart of the production provider's onRestored callback. */
class WidgetQaHostRestoreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (context.packageName != "vn.zenithas.plato.widgetdev" ||
            intent.action != AppWidgetManager.ACTION_APPWIDGET_HOST_RESTORED ||
            intent.getIntExtra(AppWidgetManager.EXTRA_HOST_ID, -1) != 20556) return
        val old = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_OLD_IDS) ?: return
        val fresh = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS) ?: return
        check(old.isNotEmpty() && old.size == fresh.size && fresh.all { it > 0 })
        val prefs = context.getSharedPreferences("widget_qa_host", Context.MODE_PRIVATE)
        val stored = JSONArray(prefs.getString("ids", "[]") ?: "[]")
        val remapped = (0 until stored.length()).map { index ->
            val id = stored.getInt(index)
            old.indexOf(id).let { if (it >= 0) fresh[it] else id }
        }
        check(prefs.edit().putString("ids", JSONArray(remapped).toString())
            .putString("restoredOldIds", JSONArray(old.toList()).toString())
            .putString("restoredNewIds", JSONArray(fresh.toList()).toString()).commit())
        Log.i("PlatoQaRestore", "Host remapped ${old.joinToString()} -> ${fresh.joinToString()}")
    }
}
