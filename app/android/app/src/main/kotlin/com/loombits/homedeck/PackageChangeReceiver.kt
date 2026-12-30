package com.loombits.homedeck

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import io.flutter.plugin.common.EventChannel

/**
 * Forwards app installs, uninstalls and updates to Dart as `{kind, package}` events on
 * EventChannel `homedeck/packages`. Registered in code by [MainActivity], never in the manifest.
 */
class PackageChangeReceiver : BroadcastReceiver(), EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onReceive(context: Context, intent: Intent) {
        val packageName = intent.data?.schemeSpecificPart ?: return
        // An update sends REMOVED + ADDED with EXTRA_REPLACING, then REPLACED: report only REPLACED.
        val replacing = intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)
        val kind = when (intent.action) {
            Intent.ACTION_PACKAGE_ADDED -> if (replacing) return else "added"
            Intent.ACTION_PACKAGE_REMOVED -> if (replacing) return else "removed"
            Intent.ACTION_PACKAGE_REPLACED -> "replaced"
            else -> return
        }
        sink?.success(mapOf("kind" to kind, "package" to packageName))
    }

    companion object {
        const val CHANNEL = "homedeck/packages"

        fun intentFilter() = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addAction(Intent.ACTION_PACKAGE_REPLACED)
            addDataScheme("package")
        }
    }
}
