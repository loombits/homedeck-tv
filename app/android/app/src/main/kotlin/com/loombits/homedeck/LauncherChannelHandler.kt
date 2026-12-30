package com.loombits.homedeck

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Answers MethodChannel `homedeck/launcher` (contract: design/technical/platform-channel.md).
 * PackageManager and bitmap work runs on a background executor; replies are posted on the main
 * thread. Every failure is caught and answered with null / false / an empty value, never thrown.
 */
class LauncherChannelHandler(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {
    private val packageManager: PackageManager = activity.packageManager
    private val executor: ExecutorService = Executors.newFixedThreadPool(2)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val images = ImageLibrary(activity)
    private val catcher = CatcherPrefs(activity)
    private val screensaver = ScreensaverControl(activity) { deviceType() == "firetv" }
    private var pendingPermission: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose() {
        pendingPermission?.success(false)
        pendingPermission = null
        channel.setMethodCallHandler(null)
        executor.shutdownNow()
    }

    /** Tells Dart that Home was pressed while HomeDeck was already in front. */
    fun sendHomePressed() {
        channel.invokeMethod("homePressed", null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val packageName = call.argument<String>("package")
        when (call.method) {
            "listApps" -> inBackground(result, fallback = null) { listApps() }
            "loadBanner" -> inBackground(result, fallback = null) { packageName?.let(::loadBanner) }
            "loadIcon" -> inBackground(result, fallback = null) { packageName?.let(::loadIcon) }
            "isDefaultHome" -> inBackground(result, fallback = false) { isDefaultHome() }
            "launchApp" -> result.success(packageName != null && launchApp(packageName))
            "openAppInfo" -> result.success(packageName != null && openAppInfo(packageName))
            "requestUninstall" -> result.success(packageName != null && requestUninstall(packageName))
            "deviceType" -> result.success(deviceType())
            "openSystemSettings" -> result.success(openSystemSettings())
            "requestImagePermission" -> requestImagePermission(result)
            "listImages" -> inBackground(result, fallback = emptyList<Any>()) { images.list() }
            "readImage" -> {
                val uri = call.argument<String>("uri")
                val maxWidth = call.argument<Int>("maxWidth") ?: 0
                val maxHeight = call.argument<Int>("maxHeight") ?: 0
                inBackground(result, fallback = null) { uri?.let { images.read(it, maxWidth, maxHeight) } }
            }
            "openAmazonHome" -> result.success(openAmazonHome())
            "catcherStatus" -> result.success(safely("notSetUp") { catcher.status() })
            "setCatcherEnabled" -> {
                catcher.enabled = call.argument<Boolean>("enabled") ?: true
                result.success(null)
            }
            "screensaverStatus" -> result.success(safely(emptyMap<String, Boolean>()) { screensaver.status() })
            "setScreensaverEnabled" -> result.success(
                safely(mapOf("mode" to "unsupported")) {
                    screensaver.setEnabled(call.argument<Boolean>("enabled") == true, call.argument<String>("previous"))
                },
            )
            else -> result.notImplemented()
        }
    }

    /** Main-thread work that must never throw across the channel. */
    private fun <T> safely(fallback: T, work: () -> T): T = try {
        work()
    } catch (e: Exception) {
        fallback
    }

    private fun imagePermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) Manifest.permission.READ_MEDIA_IMAGES
        else Manifest.permission.READ_EXTERNAL_STORAGE

    /** Asked only when the storage picker opens. The answer arrives in [onPermissionResult]. */
    private fun requestImagePermission(result: MethodChannel.Result) {
        val permission = imagePermission()
        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(arrayOf(permission), PERMISSION_REQUEST)
    }

    /** Called by [MainActivity] with the user's answer. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != PERMISSION_REQUEST) return
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermission?.success(granted)
        pendingPermission = null
    }

    /** Fire TV: Amazon's home screen, with the Home catcher paused for 2 minutes so it does not jump back. */
    private fun openAmazonHome(): Boolean {
        catcher.pausedUntil = System.currentTimeMillis() + CatcherPrefs.AMAZON_PAUSE_MS
        val intent = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_HOME)
            .setPackage(AMAZON_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return start(intent)
    }

    private fun inBackground(result: MethodChannel.Result, fallback: Any?, work: () -> Any?) {
        executor.execute {
            // Throwable, not Exception: an OutOfMemoryError from a huge picture must not kill the launcher.
            val value = try {
                work()
            } catch (e: Throwable) {
                fallback
            }
            mainHandler.post { result.success(value) }
        }
    }

    /** Launchable apps, one per package (the leanback activity wins), without HomeDeck itself. */
    private fun listApps(): List<Map<String, Any>> {
        val byPackage = LinkedHashMap<String, ResolveInfo>()
        for (category in listOf(Intent.CATEGORY_LEANBACK_LAUNCHER, Intent.CATEGORY_LAUNCHER)) {
            for (info in queryActivities(Intent(Intent.ACTION_MAIN).addCategory(category))) {
                byPackage.putIfAbsent(info.activityInfo.packageName, info)
            }
        }
        byPackage.remove(activity.packageName)
        return byPackage.values.map { info ->
            val activityInfo = info.activityInfo
            val appInfo = activityInfo.applicationInfo
            mapOf(
                "package" to activityInfo.packageName,
                "label" to info.loadLabel(packageManager).toString(),
                "activity" to activityInfo.name,
                "isSystem" to (appInfo.flags and ApplicationInfo.FLAG_SYSTEM != 0 &&
                    appInfo.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP == 0),
                "hasBanner" to (activityInfo.banner != 0 || appInfo.banner != 0),
                "versionCode" to versionCode(activityInfo.packageName),
            )
        }
    }

    /** Activity banner, then application banner, as a PNG 640 px wide at the banner's own shape. */
    private fun loadBanner(packageName: String): ByteArray? {
        val banner = launchComponent(packageName)?.let { packageManager.getActivityBanner(it) }
            ?: packageManager.getApplicationBanner(packageName)
            ?: return null
        val width = BANNER_WIDTH
        val height = if (banner.intrinsicWidth > 0 && banner.intrinsicHeight > 0) {
            (width.toLong() * banner.intrinsicHeight / banner.intrinsicWidth).toInt().coerceIn(1, width)
        } else {
            BANNER_HEIGHT
        }
        return renderPng(banner, width, height)
    }

    /** Activity icon, then application icon, as a 192x192 PNG. */
    private fun loadIcon(packageName: String): ByteArray {
        val icon = launchComponent(packageName)?.let { packageManager.getActivityIcon(it) }
            ?: packageManager.getApplicationIcon(packageName)
        return renderPng(icon, ICON_SIZE, ICON_SIZE)
    }

    private fun launchApp(packageName: String): Boolean {
        val intent = launchIntent(packageName) ?: return false
        return start(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun openAppInfo(packageName: String): Boolean = start(
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
    )

    private fun openSystemSettings(): Boolean = start(Intent(Settings.ACTION_SETTINGS))

    private fun requestUninstall(packageName: String): Boolean =
        start(Intent(Intent.ACTION_DELETE, Uri.parse("package:$packageName")))

    private fun isDefaultHome(): Boolean {
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.resolveActivity(
                home,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY)
        }
        return resolved?.activityInfo?.packageName == activity.packageName
    }

    private fun deviceType(): String = when {
        packageManager.hasSystemFeature("amazon.hardware.fire_tv") -> "firetv"
        Build.MANUFACTURER.equals("NVIDIA", ignoreCase = true) -> "shield"
        else -> "other"
    }

    private fun start(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false
    }

    private fun launchIntent(packageName: String): Intent? =
        packageManager.getLeanbackLaunchIntentForPackage(packageName)
            ?: packageManager.getLaunchIntentForPackage(packageName)

    private fun launchComponent(packageName: String): ComponentName? = launchIntent(packageName)?.component

    private fun queryActivities(intent: Intent): List<ResolveInfo> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, 0)
        }

    /** 0 when the package cannot be read, so one odd app never empties the whole list. */
    private fun versionCode(packageName: String): Long {
        val info: PackageInfo = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
        } catch (e: PackageManager.NameNotFoundException) {
            return 0
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    private fun renderPng(drawable: Drawable, width: Int, height: Int): ByteArray {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, width, height)
        drawable.draw(Canvas(bitmap))
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
        bitmap.recycle()
        return out.toByteArray()
    }

    companion object {
        const val CHANNEL = "homedeck/launcher"
        private const val PERMISSION_REQUEST = 4101
        private const val AMAZON_LAUNCHER = "com.amazon.tv.launcher"
        private const val BANNER_WIDTH = 640
        private const val BANNER_HEIGHT = 360
        private const val ICON_SIZE = 192
    }
}
