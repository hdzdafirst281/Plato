package vn.zenithas.plato.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.BroadcastReceiver
import androidx.work.*
import dev.fluttercommunity.workmanager.BackgroundWorker
import dev.fluttercommunity.workmanager.SharedPreferenceHelper
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.TimeUnit
import android.content.res.Configuration
import java.util.Locale

object WidgetRuntime {
    const val TASK = "vn.zenithas.plato.widget_refresh"
    var channel: MethodChannel? = null
    fun preferences(context: Context) = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    fun localized(context: Context, localeOverride: String? = null): Context {
        val locale = localeOverride ?: preferences(context).getString("flutter.app_lang", "en") ?: "en"
        return context.createConfigurationContext(Configuration(context.resources.configuration).apply { setLocale(Locale.forLanguageTag(locale)) })
    }
    fun ids(context: Context, type: Class<*>) = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, type))
    fun hasWidgets(context: Context) = ids(context, SquareProvider::class.java).isNotEmpty() || ids(context, CompactProvider::class.java).isNotEmpty()

    fun renderAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (provider in listOf(SquareProvider(), CompactProvider())) {
            provider.onUpdate(context, manager, ids(context, provider.javaClass), HomeWidgetPlugin.getData(context))
        }
    }

    // Use the installed workmanager_android 0.9 worker and the app's existing dispatcher handle.
    fun schedule(context: Context, immediate: Boolean = false) {
        val work = WorkManager.getInstance(context)
        if (!hasWidgets(context)) {
            work.cancelUniqueWork(TASK)
            work.cancelUniqueWork("$TASK.once")
            return
        }
        if (SharedPreferenceHelper.getCallbackHandle(context) == -1L) return
        val data = Data.Builder().putString(BackgroundWorker.DART_TASK_KEY, TASK).build()
        work.enqueueUniquePeriodicWork(TASK, ExistingPeriodicWorkPolicy.KEEP,
            PeriodicWorkRequest.Builder(WidgetRefreshWorker::class.java, 1, TimeUnit.HOURS).setInitialDelay(1, TimeUnit.HOURS).setInputData(data).build())
        // A live UI engine already owns the repositories/coalescing queue. In
        // particular, pinning must not start a competing Flutter engine during boot.
        if (immediate && channel != null) channel?.invokeMethod("widgetsChanged", null)
        if (immediate && channel == null && !preferences(context).getBoolean("flutter.home_widget_resetting", false)) {
            work.enqueueUniqueWork("$TASK.once", ExistingWorkPolicy.KEEP,
                OneTimeWorkRequest.Builder(WidgetRefreshWorker::class.java).setInputData(data).build())
        }
    }
}

class WidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action !in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED, Intent.ACTION_USER_UNLOCKED)) return
        WidgetRuntime.renderAll(context)
        WidgetRuntime.schedule(context, immediate = true)
    }
}
