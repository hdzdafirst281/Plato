package vn.zenithas.plato.widgets

import android.content.Context
import android.widget.RemoteViews
import org.json.JSONObject
import vn.zenithas.plato.R
import java.util.TimeZone
import java.util.Calendar
import java.text.SimpleDateFormat
import java.util.Locale

/** Validates display metadata only; Dart owns streak calculation and saved-rank selection. */
object SnapshotDisplay {
    data class Prepared(val data: JSONObject, val design: JSONObject, val known: Boolean)

    fun valid(input: JSONObject, now: Long = System.currentTimeMillis()): Boolean {
        fun integer(name: String) = input.opt(name) is Int || input.opt(name) is Long
        val week = Calendar.getInstance().apply {
            timeInMillis = now
            add(Calendar.DAY_OF_MONTH, -((get(Calendar.DAY_OF_WEEK) + 5) % 7))
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        val weekKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(week.time)
        week.add(Calendar.DAY_OF_MONTH, 7)
        val state = input.optString("state")
        val count = input.opt("weeklyStreak")
        val rank = input.opt("activeRankId")
        val done = input.opt("workedOutThisWeek")
        val known = state in listOf("active", "pending", "noHistory")
        val tier = if (count is Int) if (count >= 100) 3 else if (count >= 50) 2 else if (count > 0) 1 else 0 else 0
        val stateValid = if (known) count is Int && count >= 0 && rank is Int && rank in 1..8 && done is Boolean &&
            (state == "active") == done && (state != "active" || count > 0) && (state != "noHistory" || count == 0)
            else state in listOf("setupRequired", "unavailable") && input.isNull("weeklyStreak") && input.isNull("activeRankId") && done == false
        val revisionValid = !input.has("revision") || (integer("revision") &&
            input.optLong("revision") in input.optLong("generatedAt") * 1000 .. input.optLong("generatedAt") * 1000 + 999)
        return input.opt("version") == 1 && integer("generation") && input.optLong("generation", -1) >= 0 &&
            input.optString("scope").isNotBlank() && input.optString("locale") in listOf("en", "vi") &&
            integer("generatedAt") && input.optLong("generatedAt") <= now && integer("validUntil") &&
            input.optLong("validUntil") == week.timeInMillis && input.optString("localWeekStart") == weekKey &&
            input.opt("utcOffsetMinutes") == TimeZone.getDefault().getOffset(now) / 60000 &&
            input.opt("streakTier") == tier && stateValid && revisionValid
    }

    fun prepare(context: Context, input: JSONObject, now: Long = System.currentTimeMillis()): Prepared {
        val texts = WidgetRuntime.localized(context)
        val state = input.optString("state")
        val count = input.opt("weeklyStreak")
        val rank = input.opt("activeRankId")
        val done = input.opt("workedOutThisWeek")
        val generated = input.opt("generatedAt")
        val expiry = input.opt("validUntil")
        val tier = if (count is Int) if (count >= 100) 3 else if (count >= 50) 2 else if (count > 0) 1 else 0 else 0
        val valid = valid(input, now)
        val known = valid && count is Int && count >= 0 && rank is Int && rank in 1..8 && done is Boolean &&
            state in listOf("active", "pending", "noHistory") && (state == "active") == done &&
            (state != "active" || count > 0) && (state != "noHistory" || count == 0)
        val labels = if (valid) input.optJSONObject("labels") else null
        val d = WidgetRenderer.design(context)
        val rankKey = if (known) "rank_$rank" else "gold"
        // UI copy must follow the installed translation even while a pre-upgrade snapshot is retained.
        val unitTexts = if (valid) WidgetRuntime.localized(context, input.getString("locale")) else texts
        d.put("unit", unitTexts.getString(R.string.home_widget_lbl_streak_unit))
        d.put("quick", labels?.optString("quick")?.takeIf { it.isNotBlank() }
            ?: texts.getString(R.string.home_widget_btn_quick_workout))
        d.put("number", if (known) count.toString() else "—")
        d.put("showRank", known)
        if (known) d.getJSONObject("ranks").getJSONObject(rankKey).put("label",
            labels?.optString("rank")?.takeIf { it.isNotBlank() }
                ?: texts.getString(context.resources.getIdentifier("home_widget_rank_$rank", "string", context.packageName)))
        val body = if (known || (valid && state in listOf("setupRequired", "unavailable")))
            labels?.optString("body") else null
        val data = JSONObject().put("weeks", if (known) count else 0).put("done", known && done == true)
            .put("rank", rankKey).put("body", body?.takeIf { it.isNotBlank() }
                ?: texts.getString(if (WidgetRuntime.preferences(context).getBoolean("flutter.isFirstRun", true))
                    R.string.home_widget_state_setup_required else R.string.home_widget_state_unavailable))
            .put("quickAction", labels?.optString("quickAction")?.takeIf { it.isNotBlank() }
                ?: texts.getString(R.string.home_widget_semantics_start_empty_workout))
        return Prepared(data, d, known)
    }

    fun views(context: Context, width: Float, height: Float, compact: Boolean, input: JSONObject, id: Int, rasterScale: Float = 1f): RemoteViews {
        val p = prepare(context, input)
        return WidgetRenderer.views(context, width, height, compact, p.data, id, p.design, rasterScale)
    }
}
