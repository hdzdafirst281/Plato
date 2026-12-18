package vn.zenithas.plato.widgets

import android.content.Context
import androidx.concurrent.futures.CallbackToFutureAdapter
import androidx.work.ListenableWorker
import androidx.work.WorkerParameters
import com.google.common.util.concurrent.ListenableFuture
import dev.fluttercommunity.workmanager.BackgroundWorker
import io.flutter.plugin.common.MethodChannel

/** Reuses a live UI engine; headless work still enters the app's sole Dart dispatcher. */
class WidgetRefreshWorker(context: Context, private val parameters: WorkerParameters) : ListenableWorker(context, parameters) {
    private var delegate: BackgroundWorker? = null

    override fun startWork(): ListenableFuture<Result> {
        val channel = WidgetRuntime.channel
        if (channel == null) {
            val worker = BackgroundWorker(applicationContext, parameters)
            delegate = worker
            return worker.startWork()
        }
        return CallbackToFutureAdapter.getFuture { completer ->
            channel.invokeMethod("refresh", null, object : MethodChannel.Result {
                override fun success(value: Any?) { completer.set(if (value == true) Result.success() else Result.retry()) }
                override fun error(code: String, message: String?, details: Any?) { completer.set(Result.retry()) }
                override fun notImplemented() { completer.set(Result.retry()) }
            })
            "Plato widget foreground refresh"
        }
    }

    override fun onStopped() { delegate?.onStopped() }
}
