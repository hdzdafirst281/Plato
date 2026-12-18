package vn.zenithas.plato.widgets

import android.content.Context
import android.graphics.*
import android.os.Build
import android.util.TypedValue
import android.view.LayoutInflater
import android.view.View
import android.widget.RemoteViews
import android.widget.TextView
import androidx.core.graphics.PathParser
import org.json.JSONObject
import vn.zenithas.plato.R
import kotlin.math.*

/** Approved V3 artwork. Native never computes streaks, changes rank or writes workouts. */
object WidgetRenderer {
    data class Layout(val card: RectF, val icon: RectF, val number: RectF, val unit: RectF,
        val mark: RectF, val badge: RectF, val wordmark: RectF, val rankLines: List<String>,
        val rankSize: Float, val medalSize: Float, val numberSize: Float, val unitSize: Float, val quickSize: Float,
        val haloX: Float, val haloY: Float, val haloRx: Float, val haloRy: Float,
        val compact: Boolean, val mode: String, val fits: Boolean) {
        val copy get() = RectF(number).apply { union(unit) }
        val unitTop get() = unit.top
        val headerGap get() = wordmark.left - badge.right
    }
    private val fonts = mutableMapOf<Int, Typeface>()
    private val paths = mutableMapOf<String, Pair<Path, RectF>>()

    fun design(context: Context) = JSONObject(context.assets.open("home_widgets/design.json").bufferedReader().use { it.readText() })
    fun color(d: JSONObject, token: String) = Color.parseColor(d.getJSONObject("colors").getString(token))
    private fun alpha(c: Int, amount: Float) = (c and 0xffffff) or ((amount * 255).roundToInt() shl 24)
    private fun sp(context: Context, value: Float): Float = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_SP, value, context.resources.displayMetrics) / context.resources.displayMetrics.density
    private fun font(context: Context, weight: Int): Typeface = fonts.getOrPut(weight) { if (Build.VERSION.SDK_INT >= 26)
        Typeface.Builder(context.assets, "home_widgets/Roboto.ttf").setFontVariationSettings("'wght' $weight")
            .setWeight(weight).build()
        // API24–25 cannot select the bundled font's variation axis.
        else if (weight >= 900) Typeface.create("sans-serif-black", Typeface.NORMAL)
        else Typeface.create(Typeface.createFromAsset(context.assets, "home_widgets/Roboto.ttf"), if (weight >= 700) Typeface.BOLD else Typeface.NORMAL) }

    fun layout(context: Context, width: Float, height: Float, compact: Boolean, weeks: Int, rank: String = "gold", display: JSONObject? = null): Layout {
        val d = display ?: design(context)
        val numberText = d.optString("number", weeks.toString())
        val density = context.resources.displayMetrics.density
        val narrow = width < 160f
        val tight = width < 130f
        val low = height < if (compact) 88f else 170f
        val inset = if (tight) 4f else 6f
        val card = if (compact) RectF(inset, if (low) 4f else 8f, width - inset, height - if (low) 4 else 8)
            else RectF(0f, 0f, width, height)
        val template = LayoutInflater.from(context).inflate(R.layout.plato_streak_widget, null)
        val caption = template.findViewById<TextView>(R.id.plato_widget_unit).apply {
            text = d.getString("unit"); setPadding(0, 0, 0, 0); maxLines = 1
        }
        val numberPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = font(context, 900) }
        val rankPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = font(context, 900) }
        val pad = if (low || tight) 8f else if (narrow) 10f else 12f
        val logoW = if (tight) 23f else if (narrow) 26f else if (low) 40f else min(56f, width * .25f)
        val rankText = d.getJSONObject("ranks").getJSONObject(rank).getString("label")
        val medalSize = if (low || narrow) 10f else if (width < 200) 12f else 14f
        // Headers keep one line and their original anchors, including at 200% system font.
        var rankSize = min(sp(context, if (low) 8f else 11f), if (low) 10f else 12f)
        fun badgeWidth(): Float {
            rankPaint.textSize = rankSize
            return rankPaint.measureText(rankText) + medalSize + 16
        }
        while (badgeWidth() + logoW + 20 > width - pad * 2 && rankSize > 7f) rankSize -= .25f
        val badgeW = badgeWidth()
        val badgeH = max(medalSize, rankPaint.fontMetrics.descent - rankPaint.fontMetrics.ascent) + 6
        val headerY = if (low) 6f else 12f
        val headerH = max(badgeH, logoW * 24 / 66)
        val badge = if (compact) RectF() else RectF(pad, headerY + (headerH - badgeH) / 2, pad + badgeW, headerY + (headerH + badgeH) / 2)
        val wordmark = if (compact) RectF() else RectF(width - pad - logoW, headerY, width - pad, headerY + headerH)
        val markSize = if (tight) 12f else if (narrow) 14f else 19f
        val markPadding = if (tight) 10f else if (narrow) 12f else 16f
        val markRight = card.right - markPadding
        val mark = if (!compact) RectF() else RectF(markRight - markSize, card.top + markPadding,
            markRight, card.top + markPadding + markSize)
        val area = if (compact) RectF(card.left + (if (tight) 2 else if (narrow) 3 else 6), card.top + 4,
            mark.left - (if (narrow) 8 else 10), card.bottom - 4)
            else RectF(pad, headerY + headerH + if (low) 4 else 8,
                width - pad, height - 6 - 48 - if (low) 2 else 8)
        // A tablet provides more room, not an unbounded font size or a stretched hero group.
        val heroW = min(area.width(), if (compact) 260f else 280f)
        val iconSize = min(if (compact) 52f else 80f,
            min(area.height() * if (compact) .72f else .85f, heroW * if (compact) .34f else .43f))
        val gap = if (compact && !narrow) 8f else 6f
        val copyW = heroW - iconSize - gap
        var unitSize = sp(context, 11f)
        caption.setTextSize(TypedValue.COMPLEX_UNIT_PX, unitSize * density)
        unitSize *= min(1f, (copyW - 2) * density / caption.paint.measureText(caption.text.toString()))
        unitSize = unitSize.coerceAtLeast(8f)
        fun captionHeight(): Float {
            caption.setTextSize(TypedValue.COMPLEX_UNIT_PX, unitSize * density)
            caption.measure(View.MeasureSpec.makeMeasureSpec(max(1, (copyW * density).toInt() - 2), View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            return caption.measuredHeight / density + 1f
        }
        // Fit the actual native glyph metrics, not the digit count or fontScale multiplier.
        while ((captionHeight() > area.height() * .4f ||
                caption.paint.measureText(caption.text.toString()) / density + 2 > copyW) && unitSize > 8f) unitSize -= .25f
        val captionH = captionHeight()
        var size = min(sp(context, if (compact) 36f else 58f), if (compact) 48f else 72f)
        numberPaint.textSize = size
        while ((numberWidth(numberPaint, numberText) > copyW || size * 1.02f + 2 + captionH > area.height()) && size > 12f) {
            size -= .25f
            numberPaint.textSize = size
        }
        val numberW = numberWidth(numberPaint, numberText)
        val actualCopyW = max(numberW, caption.paint.measureText(caption.text.toString()) / density + 2)
        val groupW = iconSize + gap + actualCopyW
        val left = if (compact) area.left else area.centerX() - groupW / 2
        val x = left + iconSize + gap
        val totalH = size * 1.02f + 2 + captionH
        val y = area.centerY() - totalH / 2
        val numLeft = if (compact) x else x + (actualCopyW - numberW) / 2
        val icon = RectF(left, area.centerY() - iconSize / 2, left + iconSize, area.centerY() + iconSize / 2)
        val number = RectF(numLeft, y, numLeft + numberW, y + size * 1.02f)
        val unit = RectF(x, number.bottom + 2, x + actualCopyW, y + totalH)
        val quickLabel = template.findViewById<TextView>(R.id.plato_widget_quick_label)
        var quickSize = min(sp(context, 14f), 20f)
        quickLabel.setTextSize(TypedValue.COMPLEX_UNIT_PX, quickSize * density)
        while (quickLabel.paint.measureText(d.getString("quick")) / density + 38 > width - 24 && quickSize > 8f) {
            quickSize -= .25f
            quickLabel.setTextSize(TypedValue.COMPLEX_UNIT_PX, quickSize * density)
        }
        val haloX = if (compact) icon.centerX() else (icon.left + unit.right) / 2
        val haloY = area.centerY()
        // Size the light independently of its distance to an edge, including on tablets.
        val haloRx = if (compact) max(icon.width() * 1.6f, min(card.height() * .9f, card.width() * .42f))
            else width * .64f
        val haloRy = if (compact) haloRx else max(area.height() * .82f, height * .34f)
        val fits = numberW <= copyW && totalH <= area.height() &&
            caption.paint.measureText(caption.text.toString()) / density + 2 <= copyW &&
            (compact || wordmark.left - badge.right >= 20)
        return Layout(card, icon, number, unit, mark, badge, wordmark, listOf(rankText), rankSize, medalSize,
            size, unitSize, quickSize, haloX, haloY, haloRx, haloRy,
            compact, "stacked", fits)
    }

    private fun numberTracking(paint: Paint) = paint.textSize * .026f
    private fun numberWidth(paint: Paint, value: String) = paint.measureText(value) - (value.length - 1) * numberTracking(paint)

    // Five bundled SVGs are immutable. Avoid repeating expensive boolean path
    // operations for every widget instance, size and refresh.
    private fun sourcePath(d: JSONObject, name: String): Pair<Path, RectF> = paths.getOrPut(name) {
        val icon = d.getJSONObject("icons").getJSONObject(name)
        val box = icon.getJSONArray("viewBox")
        val paths = icon.getJSONArray("paths")
        val result = Path()
        for (i in 0 until paths.length()) {
            val record = paths.getJSONObject(i)
            val p = requireNotNull(PathParser.createPathFromPathData(record.getString("d")))
            if (name == "logo_p") p.fillType = Path.FillType.EVEN_ODD
            if (record.getString("transform").isNotEmpty()) {
                val match = requireNotNull(Regex("translate\\(([-.0-9]+),([-.0-9]+)\\) scale\\(([-.0-9]+),([-.0-9]+)\\)")
                    .matchEntire(record.getString("transform")))
                val (tx, ty, sx, sy) = match.destructured
                val transform = Matrix().apply { setValues(floatArrayOf(sx.toFloat(), 0f, tx.toFloat(),
                    0f, sy.toFloat(), ty.toFloat(), 0f, 0f, 1f)) }
                p.transform(transform)
            }
            if (record.getString("fill") == "black") result.op(p, Path.Op.DIFFERENCE)
            else result.op(p, Path.Op.UNION)
        }
        Pair(result, RectF(box.getDouble(0).toFloat(), box.getDouble(1).toFloat(),
            (box.getDouble(0) + box.getDouble(2)).toFloat(), (box.getDouble(1) + box.getDouble(3)).toFloat()))
    }

    private fun drawIcon(canvas: Canvas, d: JSONObject, name: String, target: RectF, paint: Paint) {
        val (source, box) = sourcePath(d, name)
        val path = Path(source)
        path.transform(Matrix().apply { setRectToRect(box, target, Matrix.ScaleToFit.CENTER) })
        canvas.drawPath(path, paint)
    }

    fun art(context: Context, width: Float, height: Float, compact: Boolean, weeks: Int, done: Boolean, rank: String = "gold", display: JSONObject? = null, rasterScale: Float = 1f): Pair<Bitmap, Layout> {
        val density = context.resources.displayMetrics.density * rasterScale
        val bitmap = Bitmap.createBitmap((width * density).roundToInt(), (height * density).roundToInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap).apply { scale(density, density) }
        val d = display ?: design(context)
        val g = layout(context, width, height, compact, weeks, rank, d)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val lit = done && weeks > 0
        val tier = if (weeks >= 100) 3 else if (weeks >= 50) 2 else if (weeks > 0) 1 else 0
        val start = color(d, arrayOf("fireBreakDark", "streakGradientStartDark", "fire2StartDark", "fire3StartDark")[tier])
        val end = color(d, arrayOf("fireBreakDark", "streakGradientEndDark", "fire2EndDark", "fire3EndDark")[tier])
        p.color = if (lit) color(d, "surfaceDark") else Color.rgb(13, 13, 13)
        val radius = d.getDouble("radius").toFloat()
        canvas.drawRoundRect(g.card, radius, radius, p)
        if (lit) {
            canvas.save()
            // The launcher owns outer bounds; keep the expanded light inside the rounded surface.
            canvas.clipPath(Path().apply { addRoundRect(g.card, radius, radius, Path.Direction.CW) })
            canvas.translate(g.haloX, g.haloY)
            canvas.scale(g.haloRx, g.haloRy)
            // Original halo strength + two percentage points; all tiers use the same opacity.
            p.shader = RadialGradient(0f, 0f, 1f, intArrayOf(alpha(start, if (compact) .36f else .30f),
                alpha(end, if (compact) .20f else .17f), Color.TRANSPARENT), floatArrayOf(0f, .44f, 1f), Shader.TileMode.CLAMP)
            canvas.drawCircle(0f, 0f, 1f, p)
            canvas.restore()
            p.shader = null
        }
        val inactive = Color.rgb(176, 176, 176)
        p.color = inactive
        if (lit) p.shader = LinearGradient(0f, g.icon.top, 0f, g.icon.bottom, start, end, Shader.TileMode.CLAMP)
        drawIcon(canvas, d, arrayOf("fire_break", "fire1", "fire2", "fire3")[tier], g.icon, p)
        p.shader = null
        p.typeface = font(context, 900)
        p.textSize = g.numberSize
        val text = d.optString("number", weeks.toString())
        val numberX = g.number.left
        val lineTop = g.number.top
        if (lit) p.shader = LinearGradient(0f, lineTop, 0f, lineTop + g.numberSize, start, end, Shader.TileMode.CLAMP)
        else p.color = inactive
        val baseline = lineTop + (g.numberSize * 1.02f - p.fontMetrics.ascent - p.fontMetrics.descent) / 2
        var cursor = numberX
        for (digit in text) {
            val glyph = digit.toString()
            canvas.drawText(glyph, cursor, baseline, p)
            cursor += p.measureText(glyph) - numberTracking(p)
        }
        p.shader = null
        if (compact) {
            p.color = Color.WHITE
            drawIcon(canvas, d, "logo_p", g.mark, p)
        } else {
            if (d.optBoolean("showRank", true)) {
            val rankStyle = d.getJSONObject("ranks").getJSONObject(rank)
            p.color = Color.parseColor(rankStyle.getString("color"))
            val rankColor = p.color
            p.textSize = g.rankSize
            val badge = g.badge
            p.color = alpha(rankColor, .1f)
            p.setShadowLayer(8f, 0f, 0f, alpha(rankColor, .15f))
            canvas.drawRoundRect(badge, badge.height() / 2, badge.height() / 2, p)
            p.clearShadowLayer()
            p.color = alpha(rankColor, .5f); p.style = Paint.Style.STROKE; p.strokeWidth = 1.25f
            canvas.drawRoundRect(badge, badge.height() / 2, badge.height() / 2, p); p.style = Paint.Style.FILL
            val medal = context.assets.open("home_widgets/" + rankStyle.getString("asset")).use { BitmapFactory.decodeStream(it) }
            val medalTarget = RectF(badge.left + 6, badge.centerY() - g.medalSize / 2,
                badge.left + 6 + g.medalSize, badge.centerY() + g.medalSize / 2)
            val medalFit = Matrix().apply { setRectToRect(RectF(0f, 0f, medal.width.toFloat(), medal.height.toFloat()),
                medalTarget, Matrix.ScaleToFit.CENTER) }
            canvas.drawBitmap(medal, medalFit, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
            p.color = rankColor
            val lineH = p.fontMetrics.descent - p.fontMetrics.ascent
            val textY = badge.centerY() - lineH * g.rankLines.size / 2 - p.fontMetrics.ascent
            for ((i, line) in g.rankLines.withIndex()) canvas.drawText(line, medalTarget.right + 4, textY + i * lineH, p)
            }
            val logo = context.assets.open("home_widgets/wordmark.png").use { BitmapFactory.decodeStream(it) }
            val target = g.wordmark
            val fit = Matrix().apply { setRectToRect(RectF(0f, 0f, logo.width.toFloat(), logo.height.toFloat()), target, Matrix.ScaleToFit.CENTER) }
            canvas.drawBitmap(logo, fit, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        }
        return Pair(bitmap, g)
    }

    fun views(context: Context, width: Float, height: Float, compact: Boolean, snapshot: JSONObject, widgetId: Int, display: JSONObject? = null, rasterScale: Float = 1f): RemoteViews {
        val weeks = if (display == null) snapshot.optInt("weeks", 0).coerceIn(0, 100000) else snapshot.optInt("weeks", 0).coerceAtLeast(0)
        val done = snapshot.optBoolean("done", false)
        val rank = snapshot.optString("rank", "gold").takeIf { (display ?: design(context)).getJSONObject("ranks").has(it) } ?: "gold"
        val (bitmap, g) = art(context, width, height, compact, weeks, done, rank, display, rasterScale)
        val density = context.resources.displayMetrics.density
        val d = display ?: design(context)
        return RemoteViews(context.packageName, R.layout.plato_streak_widget).apply {
            setImageViewBitmap(R.id.plato_widget_art, bitmap)
            setTextViewText(R.id.plato_widget_unit, d.getString("unit"))
            setTextViewTextSize(R.id.plato_widget_unit, TypedValue.COMPLEX_UNIT_PX, g.unitSize * density)
            setViewPadding(R.id.plato_widget_unit, (g.unit.left * density).roundToInt(), (g.unit.top * density).roundToInt(),
                ((width - g.unit.right) * density).roundToInt(), ((height - g.unit.bottom) * density).roundToInt())
            setTextViewText(R.id.plato_widget_quick_label, d.getString("quick"))
            setTextViewTextSize(R.id.plato_widget_quick_label, TypedValue.COMPLEX_UNIT_PX, g.quickSize * density)
            setViewVisibility(R.id.plato_widget_quick_hit, if (compact) View.GONE else View.VISIBLE)
            setContentDescription(R.id.plato_widget_root, snapshot.optString("body", WidgetRuntime.localized(context).getString(R.string.home_widget_semantics_open_workout)))
            setContentDescription(R.id.plato_widget_quick_hit, snapshot.optString("quickAction", WidgetRuntime.localized(context).getString(R.string.home_widget_semantics_start_empty_workout)))
            for ((view, action) in listOf(R.id.plato_widget_root to "openWorkout", R.id.plato_widget_quick_hit to "startEmptyWorkout")) {
                setOnClickPendingIntent(view, WidgetLaunch.pendingIntent(context, widgetId, action))
            }
        }
    }

    fun fallback(context: Context, widgetId: Int) = RemoteViews(context.packageName, R.layout.plato_widget_unavailable).apply {
        val label = WidgetRuntime.localized(context).getString(R.string.home_widget_state_unavailable)
        setTextViewText(R.id.plato_widget_fallback_label, label)
        setContentDescription(R.id.plato_widget_fallback, label)
        setOnClickPendingIntent(R.id.plato_widget_fallback, WidgetLaunch.pendingIntent(context, widgetId, "openWorkout"))
    }
}
