package vn.zenithas.plato

import io.flutter.embedding.android.FlutterActivity
import android.app.LocaleManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import vn.zenithas.plato.widgets.WidgetLaunch
import vn.zenithas.plato.widgets.WidgetRuntime

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetLaunch: Map<String, Any>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingWidgetLaunch = if (savedInstanceState == null) WidgetLaunch.accept(this, intent) else
            savedInstanceState.getString("plato.widget.pending")?.let { raw ->
                runCatching { val json = JSONObject(raw); json.keys().asSequence().associateWith { json.get(it) } }.getOrNull()
            }
        setIntent(WidgetLaunch.sanitize(intent))
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.zenithas.plato/home_widgets")
        widgetChannel = channel
        WidgetRuntime.channel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPackageName" -> result.success(packageName)
                "getPendingLaunch" -> result.success(pendingWidgetLaunch)
                "acknowledgeLaunch" -> {
                    if (pendingWidgetLaunch?.get("nonce") == call.argument<String>("nonce")) pendingWidgetLaunch = null
                    result.success(null)
                }
                "contextChanged" -> {
                    val locale = WidgetRuntime.preferences(this).getString("flutter.app_lang", "en") ?: "en"
                    if (Build.VERSION.SDK_INT >= 33 && locale in listOf("en", "vi")) {
                        val manager = getSystemService(LocaleManager::class.java)
                        if (manager.applicationLocales.toLanguageTags() != locale) manager.applicationLocales = LocaleList.forLanguageTags(locale)
                    }
                    WidgetRuntime.renderAll(applicationContext)
                    WidgetRuntime.schedule(applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        val launch = WidgetLaunch.accept(this, intent)
        val safe = WidgetLaunch.sanitize(intent)
        super.onNewIntent(safe)
        setIntent(safe)
        if (launch != null) {
            pendingWidgetLaunch = launch
            widgetChannel?.invokeMethod("launch", launch)
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        pendingWidgetLaunch?.let { outState.putString("plato.widget.pending", JSONObject(it).toString()) }
        super.onSaveInstanceState(outState)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (WidgetRuntime.channel === widgetChannel) WidgetRuntime.channel = null
        widgetChannel?.setMethodCallHandler(null)
        widgetChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
