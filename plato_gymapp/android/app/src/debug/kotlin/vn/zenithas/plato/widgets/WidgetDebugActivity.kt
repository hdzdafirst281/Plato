package vn.zenithas.plato.widgets

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.RectF
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.View
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import vn.zenithas.plato.R
import java.io.File

/** Debug-only checks of real RemoteViews after the P1 contract is applied. */
class WidgetDebugActivity : Activity() {
    private var qaHost: android.appwidget.AppWidgetHost? = null
    private val uiCheckHandler = Handler(Looper.getMainLooper())
    private var uiCheckSteps: Iterator<Unit>? = null
    private var uiCheckTurns = 0
    private var maxUiCheckBatchMs = 0L
    private var receiverProbeTurn = -1
    private val nextUiCheck = object : Runnable {
        override fun run() {
            val steps = uiCheckSteps ?: return
            val start = SystemClock.uptimeMillis()
            if (steps.hasNext()) {
                steps.next()
                maxUiCheckBatchMs = maxOf(maxUiCheckBatchMs, SystemClock.uptimeMillis() - start)
                uiCheckTurns++
                if (uiCheckTurns == 1) probeReceiverDispatch()
                uiCheckHandler.post(this)
            } else {
                uiCheckSteps = null
                if (intent.getBooleanExtra("uiChecks", false)) {
                    setContentView(WidgetUiChecks.gallery(this@WidgetDebugActivity, intent.getBooleanExtra("uiPending", false)))
                }
                writeUiDispatch(completed = true)
            }
        }
    }

    private fun probeReceiverDispatch() {
        // Unknown action deliberately exercises the real receiver's queue without rescheduling anything.
        val probe = android.content.Intent(this, com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver::class.java)
            .setAction("$packageName.QA_RECEIVER_PING")
        sendOrderedBroadcast(probe, null, object : android.content.BroadcastReceiver() {
            override fun onReceive(context: android.content.Context, intent: android.content.Intent) {
                receiverProbeTurn = uiCheckTurns
            }
        }, uiCheckHandler, RESULT_OK, null, null)
    }

    private fun writeUiDispatch(completed: Boolean) {
        File(filesDir, if (intent.getBooleanExtra("uiChecks", false)) "widget-ui-review" else "widget-evidence").apply { mkdirs() }
            .resolve("dispatch.json").writeText(JSONObject().put("completed", completed)
                .put("turns", uiCheckTurns).put("maxBatchMs", maxUiCheckBatchMs)
                .put("receiverProbeTurn", receiverProbeTurn)
                .put("receiverDispatchedDuringChecks", receiverProbeTurn in 1 until uiCheckTurns).toString())
    }
    private fun outsideFiles() = File(filesDir, "widget-evidence").apply { mkdirs() }
    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        if (intent.getBooleanExtra("uiChecks", false)) {
            setContentView(android.widget.FrameLayout(this))
            uiCheckSteps = WidgetUiChecks.steps(this).iterator()
            uiCheckHandler.post(nextUiCheck)
            return
        }
        if (intent.getBooleanExtra("uiGallery", false)) {
            check(packageName == "vn.zenithas.plato.widgetdev")
            setContentView(WidgetUiChecks.gallery(this, intent.getBooleanExtra("uiPending", false)))
            return
        }
        if (intent.getBooleanExtra("hostRelease", false)) {
            showReleaseWidgets()
            return
        }
        if (intent.getBooleanExtra("seedFixture", false)) {
            WidgetFixture.seed(this)
            setContentView(TextView(this).apply { text = "Seeded 12 synthetic workouts in isolated debug app" })
            return
        }
        if (intent.hasExtra("pin")) {
            val type = if (intent.getStringExtra("pin") == "compact") CompactProvider::class.java else SquareProvider::class.java
            android.appwidget.AppWidgetManager.getInstance(this).requestPinAppWidget(android.content.ComponentName(this, type), null, null)
            setContentView(TextView(this).apply { text = "Widget pin request" })
            return
        }
        if (intent.getBooleanExtra("cacheChecks", false)) {
            NativeCacheChecks.run(this)
            setContentView(TextView(this).apply { text = "Native cache checks completed" })
            return
        }
        check(packageName == "vn.zenithas.plato.widgetdev")
        setContentView(android.widget.FrameLayout(this))
        uiCheckSteps = sequence {
            val folder = outsideFiles()
            val actual = WidgetCache.resolve(this@WidgetDebugActivity)
            File(outsideFiles(), "actual-snapshot.json").writeText(actual.toString())
            val samples = JSONArray(File(filesDir, "widget_cases.json").readText())
            samples.put(JSONObject().put("name", "actual").put("snapshot", actual))
            val width = intent.getIntExtra("width", 172).toFloat()
            val squareH = intent.getIntExtra("squareHeight", 224).toFloat()
            val compactH = intent.getIntExtra("compactHeight", 104).toFloat()
            val density = resources.displayMetrics.density
            val results = JSONArray()
            val startedAt = android.os.SystemClock.elapsedRealtime()
            var failures = 0
            for (i in 0 until samples.length()) {
                val record = samples.getJSONObject(i)
                val name = record.getString("name")
                val input = record.getJSONObject("snapshot")
                val p = SnapshotDisplay.prepare(this@WidgetDebugActivity, input)
                for (compact in listOf(false, true)) {
                    val height = if (compact) compactH else squareH
                    val root = WidgetRenderer.views(this@WidgetDebugActivity, width, height, compact, p.data, 0, p.design).apply(this@WidgetDebugActivity, null)
                    root.measure(View.MeasureSpec.makeMeasureSpec((width * density).toInt(), View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec((height * density).toInt(), View.MeasureSpec.EXACTLY))
                    root.layout(0, 0, root.measuredWidth, root.measuredHeight)
                    val g = WidgetRenderer.layout(this@WidgetDebugActivity, width, height, compact, p.data.getInt("weeks"), p.data.getString("rank"), p.design)
                    val unit = root.findViewById<TextView>(R.id.plato_widget_unit)
                    val quick = root.findViewById<View>(R.id.plato_widget_quick_hit)
                    val quickLabel = root.findViewById<TextView>(R.id.plato_widget_quick_label)
                    fun full(text: TextView) = text.layout?.let { it.lineCount == 1 && it.getLineEnd(0) == text.text.length } ?: false
                    fun inside(rect: RectF) = rect.left >= g.card.left - .5f && rect.right <= g.card.right + .5f &&
                        rect.top >= g.card.top - .5f && rect.bottom <= g.card.bottom + .5f
                    fun intersects(a: RectF, b: RectF) = RectF.intersects(a, b)
                    val fits = g.fits && full(unit) && inside(g.icon) && inside(g.number) && inside(g.unit) &&
                        !intersects(g.icon, g.number) && !intersects(g.icon, g.unit) && !intersects(g.number, g.unit) &&
                        (if (compact) !intersects(g.mark, g.number) && !intersects(g.mark, g.unit) && !intersects(g.mark, g.icon)
                        else g.headerGap >= 20 && full(quickLabel) && quick.height / density >= 48 &&
                            maxOf(g.icon.bottom, g.unit.bottom) <= quick.top / density - 1 &&
                            kotlin.math.abs(g.number.centerX() - g.unit.centerX()) < .01f)
                    val expectedKnown = if (name == "actual") actual.optString("state") in listOf("active", "pending", "noHistory") else record.getBoolean("expectedKnown")
                    val legacyWeightValid = if (android.os.Build.VERSION.SDK_INT < 26) {
                        val number = p.design.getString("number")
                        val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                            typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.NORMAL)
                            textSize = g.numberSize
                        }
                        val width = paint.measureText(number) - (number.length - 1) * paint.textSize * .026f
                        kotlin.math.abs(g.number.width() - width) < .01f
                    } else true
                    val legacyUnitWeightValid = android.os.Build.VERSION.SDK_INT >= 26 ||
                        unit.typeface == android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.NORMAL)
                    val unitHeightFits = unit.layout.height / density <= g.unit.height() + .5f
                    val valid = fits && legacyWeightValid && legacyUnitWeightValid && unitHeightFits && p.known == expectedKnown && root.contentDescription.isNotBlank() &&
                        (p.known || (p.design.getString("number") == "—" && !p.design.getBoolean("showRank") && !p.data.getBoolean("done")))
                    if (!valid) failures++
                    results.put(JSONObject().put("name", name).put("compact", compact).put("pass", valid)
                        .put("fits", fits).put("known", p.known).put("numberSizeDp", g.numberSize).put("unitSizeDp", g.unitSize)
                        .put("legacyWeightValid", legacyWeightValid).put("unitHeightFits", unitHeightFits)
                        .put("legacyUnitWeightValid", legacyUnitWeightValid)
                        .put("geometry", g.toString()).put("unitLines", unit.layout.lineCount)
                        .put("fullUnit", full(unit)).put("fullQuick", full(quickLabel)).put("unitHeight", unit.layout.height / density)
                        .put("headerGap", g.headerGap).put("quickTop", quick.top / density))
                    if (name == "actual" || name in listOf("vi_12_true_rank5", "en_12_true_rank5", "vi_50_true_rank5", "vi_100_true_rank8", "vi_1000_true_rank8", "setupRequired")) {
                        val bitmap = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
                        root.draw(Canvas(bitmap))
                        File(folder, "${name}_${if (compact) "2x1" else "2x2"}.png").outputStream().use {
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                        }
                        bitmap.recycle()
                    }
                    yield(Unit)
                }
            }
            File(folder, "checks.json").writeText(JSONObject().put("probeVersion", 2).put("cases", results).put("failures", failures)
                .put("width", width).put("squareHeight", squareH).put("compactHeight", compactH)
                .put("fontScale", resources.configuration.fontScale).put("durationMs", android.os.SystemClock.elapsedRealtime() - startedAt)
                .put("sdk", android.os.Build.VERSION.SDK_INT).toString())
            setContentView(TextView(this@WidgetDebugActivity).apply { text = "Native widget checks: ${results.length()} / failures=$failures"; textSize = 20f })
        }.iterator()
        uiCheckHandler.post(nextUiCheck)
    }

    /** Test host only: the release app owns every provider, snapshot and PendingIntent. */
    private fun showReleaseWidgets() {
        check(packageName == "vn.zenithas.plato.widgetdev")
        val release = "vn.zenithas.plato.widgetrelease"
        val manager = android.appwidget.AppWidgetManager.getInstance(this)
        val host = android.appwidget.AppWidgetHost(this, 20556).also { qaHost = it }
        val prefs = getSharedPreferences("widget_qa_host", MODE_PRIVATE)
        if (intent.getBooleanExtra("deleteHost", false)) {
            host.deleteHost()
            prefs.edit().clear().commit()
            setContentView(TextView(this).apply { text = "QA host deleted" })
            return
        }
        val savedIds = JSONArray(prefs.getString("ids", "[]") ?: "[]")
        val ids = (0 until savedIds.length()).map { savedIds.getInt(it) }.filter {
            manager.getAppWidgetInfo(it)?.provider?.packageName == release
        }.toMutableList()
        val pairs = intent.getIntExtra("hostPairs", 1).coerceIn(1, 4)
        while (ids.size > pairs * 2) host.deleteAppWidgetId(ids.removeAt(ids.lastIndex))
        val types = listOf("SquareProvider", "CompactProvider")
        while (ids.size < pairs * 2) {
            val type = types[ids.size % 2]
            val id = host.allocateAppWidgetId()
            val provider = android.content.ComponentName(release, "vn.zenithas.plato.widgets.$type")
            check(manager.bindAppWidgetIdIfAllowed(id, provider)) { "Grant bind to the isolated QA host with adb shell appwidget grantbind" }
            ids.add(id)
        }
        prefs.edit().putString("ids", JSONArray(ids).toString())
            .putString("restoreCompletedIds", JSONArray(ids.filter {
                manager.getAppWidgetOptions(it).getBoolean(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_RESTORE_COMPLETED)
            }).toString()).commit()
        val width = intent.getIntExtra("hostWidth", 172).coerceIn(130, 360)
        val square = intent.getIntExtra("hostSquareHeight", 224).coerceIn(110, 300)
        val compact = intent.getIntExtra("hostCompactHeight", 104).coerceIn(50, 160)
        val column = android.widget.LinearLayout(this).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            setPadding(16, 16, 16, 16)
            setBackgroundColor(android.graphics.Color.rgb(16, 19, 24))
        }
        val density = resources.displayMetrics.density
        host.startListening()
        for (id in ids) {
            val info = requireNotNull(manager.getAppWidgetInfo(id))
            val small = info.provider.className.endsWith("CompactProvider")
            val height = if (small) compact else square
            val options = Bundle().apply {
                putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, width)
                putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, width)
                putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, height)
                putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, height)
                if (android.os.Build.VERSION.SDK_INT >= 31) {
                    val sizes = arrayListOf(android.util.SizeF(width.toFloat(), height.toFloat()))
                    if (intent.getBooleanExtra("multiSize", false)) {
                        for (n in 0..6) sizes.add(android.util.SizeF((130 + n * 35).toFloat(), (if (small) 50 + n * 18 else 110 + n * 30).toFloat()))
                    }
                    putParcelableArrayList(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_SIZES, sizes)
                }
            }
            val view = host.createView(this, id, info).apply { setPadding(0, 0, 0, 0) }
            manager.updateAppWidgetOptions(id, options)
            column.addView(view, android.widget.LinearLayout.LayoutParams((width * density).toInt(), (height * density).toInt()).apply { bottomMargin = 16 })
        }
        val scroll = android.widget.ScrollView(this).apply { addView(column) }
        scroll.setOnApplyWindowInsetsListener { _, insets ->
            column.setPadding(16 + insets.systemWindowInsetLeft, 16 + insets.systemWindowInsetTop,
                16 + insets.systemWindowInsetRight, 16 + insets.systemWindowInsetBottom)
            insets
        }
        setContentView(scroll)
    }

    override fun onDestroy() {
        uiCheckHandler.removeCallbacks(nextUiCheck)
        if (uiCheckSteps != null) {
            uiCheckSteps = null
            writeUiDispatch(completed = false)
        }
        qaHost?.stopListening()
        super.onDestroy()
    }
}
