package com.loombits.homedeck

import android.graphics.Color
import android.service.dreams.DreamService
import android.util.Log
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.widget.FrameLayout
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterSurfaceView
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * HomeDeck Clock, the optional Shield screensaver (design/technical/screensaver.md). The clock block is
 * drawn natively. With Animation (background "sky"), a small Flutter engine runs the `screensaverMain` entry
 * point (the home screen's moving sky) in a FlutterView under the clock; Solid background starts no
 * engine. The engine is destroyed as soon as the screensaver stops. Disabled in the manifest until the
 * user turns it on in Settings → Screensaver. Any remote key wakes the TV (not interactive).
 */
class ClockDreamService : DreamService() {
    private var engine: FlutterEngine? = null
    private var skyView: FlutterView? = null

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        isInteractive = false
        isFullscreen = true
        val loaded = SharedFiles.load(this)
        val sky = if (loaded.background == DreamBackground.SKY) startSky() else null
        // A sky that failed to start falls back to the solid (plain dark) clock.
        val data = if (sky == null && loaded.background == DreamBackground.SKY) loaded.copy(background = DreamBackground.SOLID) else loaded
        val clock = ClockDreamView(this, data)
        if (sky == null) {
            setContentView(clock)
            return
        }
        // Black behind the sky until its first frame (the FlutterView stays hidden until then).
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        root.addView(sky, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        root.addView(clock, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        setContentView(root)
    }

    override fun onDreamingStopped() {
        stopSky()
        super.onDreamingStopped()
    }

    override fun onDetachedFromWindow() {
        stopSky()
        super.onDetachedFromWindow()
    }

    /**
     * Starts the sky engine and its view (SurfaceView mode, so it sits under the window's own views).
     * No plugins are registered: the Dart side gets the files folder as an argument and needs nothing
     * else. Null if anything fails; the clock then shows on black.
     */
    private fun startSky(): FlutterView? = try {
        val flutter = FlutterEngine(this, null, false)
        engine = flutter
        val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
        flutter.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(bundle, "screensaverMain"),
            listOf(filesDir.path),
        )
        val view = FlutterView(this, FlutterSurfaceView(this))
        view.attachToFlutterEngine(flutter)
        skyView = view
        // No Activity drives this engine's lifecycle, so tell the Dart side it is on screen.
        flutter.lifecycleChannel.appIsResumed()
        view
    } catch (e: Throwable) {
        // Throwable, not Exception: a native-library LinkageError would otherwise crash the launcher's process.
        Log.w(TAG, "Weather sky could not start; showing the clock on black", e)
        stopSky()
        null
    }

    /** Detaches the view and destroys the engine (frees its memory); safe to call more than once. */
    private fun stopSky() {
        skyView?.detachFromFlutterEngine()
        skyView = null
        engine?.let {
            it.lifecycleChannel.appIsDetached()
            it.destroy()
        }
        engine = null
    }

    private companion object {
        const val TAG = "HomeDeck"
    }
}
