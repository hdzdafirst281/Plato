package vn.zenithas.plato.widgets

import android.app.backup.BackupAgentHelper
import android.app.backup.SharedPreferencesBackupHelper

/** QA key/value backup: only AppWidgetHost IDs; no Flutter prefs, DB or account data. */
class WidgetQaBackupAgent : BackupAgentHelper() {
    override fun onCreate() {
        check(packageName == "vn.zenithas.plato.widgetdev")
        addHelper("widget-host-ids", SharedPreferencesBackupHelper(this, "widget_qa_host"))
    }
}
