# Manifest components and WorkManager workers use their libraries' consumer rules.
# Widget rank fallback strings are retained by res/raw/keep.xml.
# WorkManager persists this class name across application upgrades.
-keep class vn.zenithas.plato.widgets.WidgetRefreshWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
