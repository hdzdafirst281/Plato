package vn.zenithas.plato.widgets

import android.content.Context
import android.content.SharedPreferences
import android.content.Intent
import android.net.Uri
import androidx.work.WorkManager
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Real SharedPreferences/CAS checks in a debug-only, isolated test package. */
object NativeCacheChecks {
    fun run(context: Context) {
        check(context.packageName.endsWith(".widgetdev"))
        val prefs = WidgetRuntime.preferences(context)
        val data = HomeWidgetPlugin.getData(context)
        val keys = listOf("flutter.home_widget_scope", "flutter.home_widget_generation", "flutter.app_lang", "flutter.isFirstRun", "flutter.home_widget_resetting", "flutter.home_widget_reset_failed")
        val backup = keys.associateWith { prefs.all[it] }
        val cacheBackup = listOf(WidgetCache.SNAPSHOT, WidgetCache.CANDIDATE).associateWith { data.getString(it, null) }
        val output = JSONArray()
        fun result(name: String, test: Boolean) { output.put(JSONObject().put("name", name).put("pass", test)) }
        fun candidate(scope: String, generation: Long, revision: Long): JSONObject {
            val source = JSONArray(File(context.filesDir, "widget_cases.json").readText())
            val seed = (0 until source.length()).map { source.getJSONObject(it).getJSONObject("snapshot") }
                .first { it.optString("state") == "active" && it.optString("locale") == "vi" }
            val generated = System.currentTimeMillis() - 1000
            return JSONObject(seed.toString()).put("scope", scope).put("generation", generation)
                .put("generatedAt", generated).put("revision", generated * 1000 + revision)
        }
        fun publish(input: JSONObject) {
            check(data.edit().putString(WidgetCache.CANDIDATE, input.toString()).commit())
        }
        try {
            WorkManager.getInstance(context).cancelUniqueWork(WidgetRuntime.TASK)
            WorkManager.getInstance(context).cancelUniqueWork("${WidgetRuntime.TASK}.once")
            check(prefs.edit().putString("flutter.home_widget_scope", "test_a").putLong("flutter.home_widget_generation", 1)
                .putString("flutter.app_lang", "vi").putBoolean("flutter.isFirstRun", false).putBoolean("flutter.home_widget_resetting", false).putBoolean("flutter.home_widget_reset_failed", false).commit())
            data.edit().remove(WidgetCache.SNAPSHOT).commit()
            val first = candidate("test_a", 1, 10)
            publish(first)
            result("valid candidate promotes atomically", WidgetCache.resolve(context).optLong("revision") == first.getLong("revision"))
            val older = JSONObject(first.toString()).put("revision", first.getLong("revision") - 5)
            publish(older)
            result("out-of-order same-scope worker cannot replace newer cache", WidgetCache.resolve(context).optLong("revision") == first.getLong("revision"))
            val failed = JSONObject(first.toString()).put("revision", first.getLong("revision") + 10)
                .put("state", "unavailable").put("weeklyStreak", JSONObject.NULL).put("activeRankId", JSONObject.NULL)
                .put("workedOutThisWeek", false).put("streakTier", 0)
            publish(failed)
            result("read error retains fresh known data in same context", WidgetCache.resolve(context).optLong("revision") == first.getLong("revision"))
            prefs.edit().putString("flutter.home_widget_scope", "test_b").putLong("flutter.home_widget_generation", 2).commit()
            publish(first)
            result("switch clears cached data before new account is read", WidgetCache.resolve(context).length() == 0)
            val second = candidate("test_b", 2, 20)
            publish(second)
            result("new scope may publish", WidgetCache.resolve(context).optString("scope") == "test_b")
            publish(first)
            result("old account worker cannot overwrite new-account cache", WidgetCache.resolve(context).optString("scope") == "test_b")
            val malformed = JSONObject(second.toString()).put("weeklyStreak", "1000")
            publish(malformed)
            result("malformed candidate cannot poison usable cache", WidgetCache.resolve(context).optLong("revision") == second.getLong("revision"))
            publish(JSONObject(second.toString()).put("revision", Long.MAX_VALUE))
            result("forged ordering metadata rejected", WidgetCache.resolve(context).optLong("revision") == second.getLong("revision"))
            prefs.edit().putBoolean("flutter.home_widget_resetting", true).commit()
            result("reset hides all previous data", WidgetCache.resolve(context).length() == 0)
            prefs.edit().putBoolean("flutter.home_widget_resetting", false).commit()
            prefs.edit().putBoolean("flutter.home_widget_reset_failed", true).commit()
            result("failed wipe cannot restore a known cache", WidgetCache.resolve(context).length() == 0)
            prefs.edit().putBoolean("flutter.home_widget_reset_failed", false).commit()
            data.edit().putString(WidgetCache.SNAPSHOT, "{").putString(WidgetCache.CANDIDATE, "{").commit()
            result("truncated JSON safely becomes neutral", WidgetCache.resolve(context).length() == 0)
            publish(JSONObject(second.toString()).put("validUntil", 1))
            result("old-week candidate is never displayed", WidgetCache.resolve(context).length() == 0)
            publish(second)
            prefs.edit().putString("flutter.app_lang", "en").commit()
            result("locale change invalidates old-language cache", WidgetCache.resolve(context).length() == 0)
            val square = WidgetRuntime.ids(context, SquareProvider::class.java).first()
            val compact = WidgetRuntime.ids(context, CompactProvider::class.java).first()
            fun launch(uri: String, action: String = "vn.zenithas.plato.widget.OPEN_WORKOUT") =
                Intent(action).setData(Uri.parse(uri))
            val valid = launch("plato-widget://openWorkout/$square")
            result("owned body intent accepted", WidgetLaunch.accept(context, valid)?.get("action") == "openWorkout")
            result("later real delivery has a new nonce", WidgetLaunch.accept(context, valid)?.get("nonce") != WidgetLaunch.accept(context, valid)?.get("nonce"))
            result("owned square quick intent accepted", WidgetLaunch.accept(context, launch("plato-widget://startEmptyWorkout/$square", "vn.zenithas.plato.widget.QUICK_WORKOUT")) != null)
            for ((name, bad) in listOf(
                "wrong scheme" to launch("https://openWorkout/$square"),
                "wrong action" to launch("plato-widget://openWorkout/$square", "unexpected"),
                "query payload" to launch("plato-widget://openWorkout/$square?extra=1"),
                "fragment payload" to launch("plato-widget://openWorkout/$square#extra"),
                "invalid id" to launch("plato-widget://openWorkout/not-an-id"),
                "unowned id" to launch("plato-widget://openWorkout/2147483647"),
                "history replay" to Intent(valid).addFlags(Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY),
                "compact quick action" to launch("plato-widget://startEmptyWorkout/$compact", "vn.zenithas.plato.widget.QUICK_WORKOUT")
            )) result("reject $name", WidgetLaunch.accept(context, bad) == null)
            result("widget URI removed before Flutter routing", WidgetLaunch.sanitize(valid).data == null)
        } catch (error: Exception) {
            output.put(JSONObject().put("name", "native check exception").put("pass", false).put("error", error.toString()))
        } finally {
            val edit = prefs.edit()
            for ((key, value) in backup) when(value) {
                is String -> edit.putString(key, value)
                is Long -> edit.putLong(key, value)
                is Boolean -> edit.putBoolean(key, value)
                else -> edit.remove(key)
            }
            edit.commit()
            val restore = data.edit()
            for ((key, value) in cacheBackup) if (value == null) restore.remove(key) else restore.putString(key, value)
            restore.commit()
        }
        File(context.filesDir, "widget-evidence").apply { mkdirs() }.resolve("cache-checks.json")
            .writeText(JSONObject().put("cases", output).put("failures", (0 until output.length()).count { !output.getJSONObject(it).getBoolean("pass") }).toString(2))
    }
}
