package vn.zenithas.plato.widgets

import android.content.Context
import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Imports a declared synthetic fixture; never exports a database or account preferences. */
object WidgetFixture {
    fun seed(context: Context) {
        check(context.packageName == "vn.zenithas.plato.widgetdev")
        val prefs = WidgetRuntime.preferences(context)
        val oldProfile = runCatching { JSONObject(prefs.getString("flutter.USER_PROFILE", "{}") ?: "{}") }.getOrDefault(JSONObject())
        check(oldProfile.optString("id", "").let { it.isEmpty() || it == "null" }) { "Only anonymous verification profiles are allowed" }
        val input = JSONArray(File(context.filesDir, "synthetic-history.json").readText())
        check(input.length() == 12)
        val file = context.getDatabasePath("plato_app_database.db")
        check(file.isFile) { "Initialize the isolated app database first" }
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.rawQuery("SELECT COUNT(*) FROM workout_history_local WHERE id NOT LIKE 'widget-fixture-%'", null).use { cursor ->
                cursor.moveToFirst(); check(cursor.getInt(0) == 0) { "Refusing to replace non-fixture history" }
            }
            db.beginTransaction()
            try {
                db.delete("workout_history_local", "id LIKE ?", arrayOf("widget-fixture-%"))
                for (index in 0 until input.length()) {
                    val record = input.getJSONObject(index)
                    check(record.getString("id") == "widget-fixture-$index")
                    val values = ContentValues().apply {
                        put("id", record.getString("id")); put("name", "Widget verification")
                        put("startTime", record.getLong("startTime")); put("endTime", record.getLong("endTime"))
                        put("durationSeconds", 60); put("totalCaloriesBurned", 0); put("totalVolume", 0)
                        put("totalSets", 1); put("xpEarned", 0); put("prCount", 0); put("isDeleted", 0)
                        put("payloadJson", record.getString("payloadJson")); put("syncStatus", "SYNCED")
                        put("updatedAt", System.currentTimeMillis())
                    }
                    check(db.insertOrThrow("workout_history_local", null, values) != -1L)
                }
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        val profile = JSONObject().put("name", "Widget verification").put("current_rank_id", 5)
            .put("target_macros", JSONObject()).put("body_metrics", JSONObject())
        val edit = prefs.edit().putString("flutter.USER_PROFILE", profile.toString())
            .putString("flutter.app_lang", "vi").putBoolean("flutter.isFirstRun", false)
            .putBoolean("flutter.hasAskedPrePermission", true).putBoolean("flutter.isBackgroundWorkoutEnabled", false)
        for (key in listOf("tour_workout", "tour_log_workout", "tour_calendar", "tour_nutrition", "tour_timer_play_btn", "tour_exercise_library"))
            edit.putBoolean("flutter.$key", true)
        check(edit.commit())
        HomeWidgetPlugin.getData(context).edit().remove(WidgetCache.SNAPSHOT).remove(WidgetCache.CANDIDATE).commit()
    }
}
