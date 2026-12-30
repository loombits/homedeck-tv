package com.loombits.homedeck

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** HomeDeck's only activity: the home screen. Wires the two channels and the package receiver. */
class MainActivity : FlutterActivity() {
    private val packageReceiver = PackageChangeReceiver()
    private var launcherHandler: LauncherChannelHandler? = null
    private val homePress = HomePressTracker()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        launcherHandler = LauncherChannelHandler(this, MethodChannel(messenger, LauncherChannelHandler.CHANNEL))
        EventChannel(messenger, PackageChangeReceiver.CHANNEL).setStreamHandler(packageReceiver)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A cold start by the catcher: tell Dart too, though a fresh home screen already starts on the dock.
        if (consumeFromCatcher(intent)) launcherHandler?.sendHomePressed()
        // Context-registered and not exported, so only the system can deliver to it.
        val filter = PackageChangeReceiver.intentFilter()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(packageReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(packageReceiver, filter)
        }
    }

    override fun onDestroy() {
        unregisterReceiver(packageReceiver)
        launcherHandler?.dispose()
        launcherHandler = null
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        homePress.onResume()
    }

    override fun onStop() {
        homePress.onStop()
        super.onStop()
    }

    @Deprecated("Still the way a FlutterActivity receives permission answers")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        @Suppress("DEPRECATION")
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        launcherHandler?.onPermissionResult(requestCode, grantResults)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Home pressed while HomeDeck is already on screen. Coming back from another app also
        // delivers a HOME intent, but then HomeDeck was stopped first and focus must stay put
        // (see HomePressTracker). Fire TV: a start by the Home catcher is always a Home press
        // (HomeDeck is not the real home there).
        val fromCatcher = consumeFromCatcher(intent)
        if (fromCatcher || homePress.isHomePress(intent.hasCategory(Intent.CATEGORY_HOME))) {
            launcherHandler?.sendHomePressed()
        }
    }

    /** Reads and removes the catcher's extra, so a later recreate does not count it again. */
    private fun consumeFromCatcher(intent: Intent?): Boolean {
        if (intent == null || !intent.getBooleanExtra(EXTRA_FROM_CATCHER, false)) return false
        intent.removeExtra(EXTRA_FROM_CATCHER)
        return true
    }

    companion object {
        /** Set by [HomeCatcherService]: this start is the user pressing Home on a Fire TV. */
        const val EXTRA_FROM_CATCHER = "com.loombits.homedeck.extra.FROM_CATCHER"
    }
}
