package vn.zenithas.plato.widgets

import android.content.Context
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject

/** Dart writes candidates. Only this native, serialized gate writes the displayed snapshot. */
object WidgetCache {
    const val SNAPSHOT = "plato_widget_snapshot_v1"
    const val CANDIDATE = "plato_widget_candidate_v1"

    private fun belongsToCurrentContext(context: Context, input: JSONObject): Boolean {
        val prefs = WidgetRuntime.preferences(context)
        return !prefs.getBoolean("flutter.home_widget_resetting", false) &&
            !prefs.getBoolean("flutter.home_widget_reset_failed", false) &&
            input.optString("scope") == prefs.getString("flutter.home_widget_scope", null) &&
            input.optLong("generation", -1) == prefs.getLong("flutter.home_widget_generation", 0) &&
            input.optString("locale") == prefs.getString("flutter.app_lang", "en") &&
            (prefs.getBoolean("flutter.isFirstRun", true).not() || input.optString("state") == "setupRequired") &&
            SnapshotDisplay.valid(input)
    }

    private fun parse(raw: String?) = runCatching { JSONObject(raw ?: "{}") }.getOrDefault(JSONObject())
    private fun revision(input: JSONObject) = input.optLong("revision", input.optLong("generatedAt", 0) * 1000)

    @Synchronized
    fun resolve(context: Context): JSONObject {
        val data = HomeWidgetPlugin.getData(context)
        var cached = parse(data.getString(SNAPSHOT, null))
        val validCache = belongsToCurrentContext(context, cached)
        val candidate = parse(data.getString(CANDIDATE, null))
        if (belongsToCurrentContext(context, candidate) && (!validCache || revision(candidate) > revision(cached))) {
            // A transient read error must not replace usable, fresh data in the same scope.
            val keepGood = validCache && !cached.isNull("weeklyStreak") && candidate.optString("state") == "unavailable"
            if (!keepGood && data.edit().putString(SNAPSHOT, candidate.toString()).commit()) cached = candidate
        }
        if (!belongsToCurrentContext(context, cached)) {
            data.edit().remove(SNAPSHOT).apply()
            return JSONObject()
        }
        return cached
    }
}
