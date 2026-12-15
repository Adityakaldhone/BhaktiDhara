package com.kaldhone.bhaktidhara

import android.Manifest
import android.app.ActivityManager
import android.app.WallpaperManager
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val LOCATION_PERMISSION_REQUEST_CODE = 9109

        // The engine of an activity Android is recreating for a configuration
        // change, handed to the new activity.
        private var retainedEngine: FlutterEngine? = null
    }

    // Android recreates the activity for configuration changes it won't let
    // apps handle themselves, such as the system colours changing after a new
    // wallpaper (Android 12+). Keeping the engine across that keeps the Dart
    // app, its screens and its state as they were, instead of a cold restart.
    // On a real exit the engine is destroyed as before.
    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        val engine = retainedEngine
        retainedEngine = null
        return engine
    }

    override fun shouldDestroyEngineWithHost(): Boolean {
        if (isChangingConfigurations) {
            retainedEngine = flutterEngine
            return false
        }
        return true
    }

    private var pendingLocationPermissionResult: MethodChannel.Result? = null
    private val vibrator: Vibrator? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)
                ?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    // Untagged short vibrations are reclassified by Android as USAGE_TOUCH and
    // dropped when touch haptics are off (the default on vivo and others).
    // Tagging them as media keeps them under the media vibration setting.
    private fun play(v: Vibrator, effect: VibrationEffect) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            v.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_MEDIA))
        } else {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            @Suppress("DEPRECATION")
            v.vibrate(effect, attrs)
        }
    }


    // Device facts for Dart's DeviceTier, read before the first frame without a
    // platform channel: old, small or 32-bit phones get lighter visuals and
    // skip session recording.
    override fun getDartEntrypointArgs(): List<String> {
        val args = mutableListOf("sdk=${Build.VERSION.SDK_INT}")
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
            if (am != null) {
                val info = ActivityManager.MemoryInfo()
                am.getMemoryInfo(info)
                args += "ram_mb=${info.totalMem / (1024 * 1024)}"
                args += "low_ram=${am.isLowRamDevice}"
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                args += "is64=${android.os.Process.is64Bit()}"
            } else {
                args += "is64=false"
            }
        } catch (_: Throwable) {
        }
        return super.getDartEntrypointArgs()?.plus(args) ?: args
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Sets a downloaded wallpaper on the home screen, the lock screen or
        // both. The file is decoded off the main thread; Android scales it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bhaktidhara/wallpaper")
            .setMethodCallHandler { call, result ->
                if (call.method != "setWallpaper") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                val which = when (call.argument<String>("target")) {
                    "home" -> WallpaperManager.FLAG_SYSTEM
                    "lock" -> WallpaperManager.FLAG_LOCK
                    else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                }
                val file = path?.let { File(it) }
                if (file == null || !file.isFile) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                val main = Handler(Looper.getMainLooper())
                Thread {
                    val ok = try {
                        FileInputStream(file).use { stream ->
                            WallpaperManager.getInstance(applicationContext)
                                .setStream(stream, null, true, which) != 0
                        }
                    } catch (_: Throwable) {
                        false
                    }
                    main.post { result.success(ok) }
                }.start()
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bhaktidhara/vibration")
            .setMethodCallHandler { call, result ->
                val v = vibrator
                if (v == null || !v.hasVibrator()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "vibrate" -> {
                        val ms = (call.argument<Int>("duration") ?: 30).toLong()
                        val amplitude = call.argument<Int>("amplitude") ?: -1
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val amp = if (amplitude in 1..255 && v.hasAmplitudeControl()) {
                                amplitude
                            } else {
                                VibrationEffect.DEFAULT_AMPLITUDE
                            }
                            play(v, VibrationEffect.createOneShot(ms, amp))
                        } else {
                            @Suppress("DEPRECATION")
                            v.vibrate(ms)
                        }
                        result.success(true)
                    }
                    "pattern" -> {
                        val timings = call.argument<List<Int>>("pattern")
                            ?.map { it.toLong() }?.toLongArray()
                        if (timings == null || timings.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            play(v, VibrationEffect.createWaveform(timings, -1))
                        } else {
                            @Suppress("DEPRECATION")
                            v.vibrate(timings, -1)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bhaktidhara/location_permission")
            .setMethodCallHandler { call, result ->
                if (call.method != "requestLocationPermission") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val fineGranted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.ACCESS_FINE_LOCATION,
                ) == PackageManager.PERMISSION_GRANTED
                val coarseGranted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ) == PackageManager.PERMISSION_GRANTED
                if (fineGranted || coarseGranted || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                    result.success("whileInUse")
                    return@setMethodCallHandler
                }
                // Clear any stale callback before issuing a new request so a
                // MethodChannel.Result can never receive two replies.
                pendingLocationPermissionResult?.success("denied")
                pendingLocationPermissionResult = result
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION,
                    ),
                    LOCATION_PERMISSION_REQUEST_CODE,
                )
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == LOCATION_PERMISSION_REQUEST_CODE) {
            val pending = pendingLocationPermissionResult
            pendingLocationPermissionResult = null
            if (pending == null) return

            if (grantResults.isEmpty()) {
                pending.success("denied")
                return
            }
            val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
            if (granted) {
                pending.success("whileInUse")
                return
            }
            val canShowRationale =
                ActivityCompat.shouldShowRequestPermissionRationale(
                    this,
                    Manifest.permission.ACCESS_FINE_LOCATION,
                ) || ActivityCompat.shouldShowRequestPermissionRationale(
                    this,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                )
            pending.success(if (canShowRationale) "denied" else "deniedForever")
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        pendingLocationPermissionResult = null
        super.onDestroy()
    }
}
