package vn.zenithas.plato.widgets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.RectF
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.graphics.ColorUtils
import org.json.JSONArray
import org.json.JSONObject
import vn.zenithas.plato.R
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import kotlin.math.abs
import kotlin.math.roundToInt

/** Native rendering regression and review surface. Does not touch app data or auth. */
object WidgetUiChecks {
    private fun view(context: Context, width: Float, height: Float, compact: Boolean, weeks: Int, done: Boolean): View {
        val snapshot = JSONObject().put("weeks", weeks).put("done", done).put("rank", "diamond")
        return WidgetRenderer.views(context, width, height, compact, snapshot, 0).apply(context, null).apply {
            val density = context.resources.displayMetrics.density
            measure(View.MeasureSpec.makeMeasureSpec((width * density).roundToInt(), View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec((height * density).roundToInt(), View.MeasureSpec.EXACTLY))
            layout(0, 0, measuredWidth, measuredHeight)
        }
    }

    // Keep detached View work on the main thread, but release the Looper after each case.
    fun steps(context: Context): Sequence<Unit> = sequence {
        check(context.packageName == "vn.zenithas.plato.widgetdev")
        val out = File(context.filesDir, "widget-ui-review").apply { mkdirs() }
        val cases = JSONArray()
        val light = JSONArray()
        val density = context.resources.displayMetrics.density
        val sizes = listOf(floatArrayOf(172f, 224f, 104f), floatArrayOf(304f, 233f, 108f),
            floatArrayOf(130f, 110f, 50f), floatArrayOf(120f, 110f, 50f),
            floatArrayOf(360f, 110f, 50f), floatArrayOf(480f, 320f, 160f), floatArrayOf(600f, 400f, 180f))
        var failures = 0
        val design = WidgetRenderer.design(context)
        val caption = design.getString("unit")
        check(caption == "tuần") { "Exported VI caption must come from the synced Sheet" }
        val monday = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_MONTH, -((get(Calendar.DAY_OF_WEEK) + 5) % 7))
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        val weekKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(monday.time)
        monday.add(Calendar.DAY_OF_MONTH, 7)
        val upgraded = JSONArray()
        for ((locale, old, expected) in listOf(Triple("vi", "tuần liên tiếp", "tuần"), Triple("en", "week streak", "wk"))) {
            val now = System.currentTimeMillis()
            val cached = JSONObject().put("version", 1).put("generation", 0).put("scope", "widget-ui-test")
                .put("generatedAt", now - 1).put("validUntil", monday.timeInMillis).put("localWeekStart", weekKey)
                .put("utcOffsetMinutes", TimeZone.getDefault().getOffset(now) / 60000).put("locale", locale)
                .put("state", "active").put("weeklyStreak", 12).put("activeRankId", 5).put("workedOutThisWeek", true)
                .put("streakTier", 1).put("labels", JSONObject().put("unit", old))
            val prepared = SnapshotDisplay.prepare(context, cached)
            val valid = prepared.known && prepared.design.getString("unit") == expected && prepared.data.getInt("weeks") == 12
            if (!valid) failures++
            upgraded.put(JSONObject().put("locale", locale).put("old", old).put("actual", prepared.design.getString("unit")).put("pass", valid))
        }
        for (size in sizes) for (compact in listOf(false, true)) {
            val width = size[0]
            val height = size[if (compact) 2 else 1]
            for (weeks in listOf(0, 12, 50, 100, 1000, 100000)) for (done in listOf(false, true)) {
                val root = view(context, width, height, compact, weeks, done)
                val g = WidgetRenderer.layout(context, width, height, compact, weeks, "diamond")
                val (art, _) = WidgetRenderer.art(context, width, height, compact, weeks, done, "diamond")
                val unit = root.findViewById<TextView>(R.id.plato_widget_unit)
                val quick = root.findViewById<View>(R.id.plato_widget_quick_hit)
                fun inside(r: RectF) = r.left >= g.card.left - .5f && r.top >= g.card.top - .5f &&
                    r.right <= g.card.right + .5f && r.bottom <= g.card.bottom + .5f
                val balanced = !compact || abs((g.card.right - g.mark.right) - (g.mark.top - g.card.top)) < .01f
                val clear = if (compact) inside(g.mark) && !RectF.intersects(g.mark, g.number) &&
                    !RectF.intersects(g.mark, g.unit) && !RectF.intersects(g.mark, g.icon)
                    else g.headerGap >= 20 && quick.height / density >= 48 &&
                        maxOf(g.icon.bottom, g.unit.bottom) <= quick.top / density - 1
                val expanded = if (compact) g.haloRx > g.haloX && abs(g.haloRx - g.haloRy) < .01f
                    else g.haloRx * 2 > width && g.haloRy >= g.icon.height()
                val full = unit.text.toString() == caption && unit.layout.lineCount == 1 &&
                    unit.layout.getLineEnd(0) == caption.length && unit.layout.height / density <= g.unit.height() + .5f
                val corners = Color.alpha(art.getPixel(0, 0)) == 0 && Color.alpha(art.getPixel(art.width - 1, 0)) == 0 &&
                    Color.alpha(art.getPixel(0, art.height - 1)) == 0 && Color.alpha(art.getPixel(art.width - 1, art.height - 1)) == 0
                val background = art.getPixel((g.card.centerX() * density).toInt(), ((g.card.bottom - 2) * density).toInt())
                val unlit = (done && weeks > 0) || background == Color.rgb(13, 13, 13)
                val valid = g.fits && inside(g.icon) && inside(g.number) && inside(g.unit) && balanced && clear && expanded && full && corners && unlit
                if (!valid) failures++
                cases.put(JSONObject().put("width", width).put("height", height).put("compact", compact)
                    .put("weeks", weeks).put("done", done).put("pass", valid).put("balancedLogo", balanced)
                    .put("clear", clear).put("expanded", expanded).put("fullCaption", full).put("transparentCorners", corners)
                    .put("blackWhenUnlit", unlit).put("geometry", g.toString()))
                if (width == 304f && weeks in listOf(0, 12, 50, 100, 1000)) {
                    val image = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
                    root.draw(Canvas(image))
                    File(out, "${weeks}_${done}_${if (compact) "2x1" else "2x2"}.png").outputStream().use {
                        image.compress(Bitmap.CompressFormat.PNG, 100, it)
                    }
                    image.recycle()
                }
                art.recycle()
                yield(Unit)
            }
            val samples = JSONArray()
            val clean = JSONObject(design.toString()).put("number", "").put("showRank", false)
            // Normalize the palette so this tests intensity, not different hues' natural luminance.
            val colors = clean.getJSONObject("colors")
            for (token in listOf("fire2StartDark", "fire3StartDark")) colors.put(token, colors.getString("streakGradientStartDark"))
            for (token in listOf("fire2EndDark", "fire3EndDark")) colors.put(token, colors.getString("streakGradientEndDark"))
            var reference: Int? = null
            for (weeks in listOf(12, 50, 100)) {
                val (art, g) = WidgetRenderer.art(context, width, height, compact, weeks, true, "diamond", clean)
                // Probe the background away from flame, numeral, wordmark and rank.
                val x = if (compact) g.haloX + g.haloRx * .72f else g.haloX
                val y = if (compact) g.haloY + g.haloRy * .40f else g.haloY - g.haloRy * .65f
                val pixel = art.getPixel((x * density).roundToInt(), (y * density).roundToInt())
                val luminance = ColorUtils.calculateLuminance(pixel)
                val sameIntensity = reference == null || pixel == reference
                if (!sameIntensity) failures++
                samples.put(JSONObject().put("weeks", weeks).put("luminance", luminance).put("sameIntensity", sameIntensity)
                    .put("x", x).put("y", y))
                reference = pixel
                art.recycle()
                yield(Unit)
            }
            light.put(JSONObject().put("width", width).put("height", height).put("compact", compact).put("tiers", samples))
        }
        File(out, "checks.json").writeText(JSONObject().put("cases", cases).put("brightness", light).put("cachedCaptionUpgrade", upgraded)
            .put("failures", failures).put("fontScale", context.resources.configuration.fontScale).put("sdk", android.os.Build.VERSION.SDK_INT).toString())
    }

    fun gallery(context: Context, pending: Boolean): View {
        val density = context.resources.displayMetrics.density
        val box = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL; setBackgroundColor(Color.rgb(17, 20, 25)); setPadding(20, 12, 20, 12) }
        for (weeks in if (pending) listOf(1000, 0) else listOf(12, 50, 1000)) {
            box.addView(TextView(context).apply { text = "$weeks · ${if (pending) "pending" else "active"} · native RemoteViews"; setTextColor(Color.LTGRAY); textSize = 11f; setPadding(8, 8, 0, 8) })
            val row = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL; gravity = android.view.Gravity.CENTER_VERTICAL }
            row.addView(view(context, 224f, 224f, false, weeks, !pending), LinearLayout.LayoutParams((224 * density).roundToInt(), (224 * density).roundToInt()))
            row.addView(view(context, 224f, 104f, true, weeks, !pending), LinearLayout.LayoutParams((224 * density).roundToInt(), (104 * density).roundToInt()).apply { leftMargin = (12 * density).roundToInt() })
            box.addView(row)
        }
        return box
    }
}
