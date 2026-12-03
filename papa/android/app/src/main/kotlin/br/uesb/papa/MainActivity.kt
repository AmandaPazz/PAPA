package br.uesb.papa

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Main Android activity hosting the Flutter engine and exposing native
 * haptic feedback and daily study reminder channels.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "br.uesb.papa/device_feedback"
    private val notificationPermissionRequestCode = 7001

    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "vibrate" -> {
                        val type = call.argument<String>("type") ?: "light"
                        triggerVibration(type)
                        result.success(true)
                    }

                    "hasNotificationPermission" -> {
                        result.success(StudyReminderHelper.hasNotificationPermission(this))
                    }

                    "requestNotificationPermission" -> {
                        requestNotificationPermission(result)
                    }

                    "scheduleDailyReminder" -> {
                        val hour = call.argument<Int>("hour") ?: 19
                        val minute = call.argument<Int>("minute") ?: 0
                        StudyReminderHelper.scheduleDailyReminder(this, hour, minute)
                        result.success(true)
                    }

                    "cancelDailyReminder" -> {
                        StudyReminderHelper.cancelDailyReminder(this)
                        result.success(true)
                    }

                    "showTestNotification" -> {
                        val title = call.argument<String>("title")
                            ?: "Hora de praticar no PAPA! 🤖"
                        val body = call.argument<String>("body")
                            ?: "Suas notificações do PAPA estão funcionando!"
                        val posted = StudyReminderHelper.showNotification(
                            context = this,
                            title = title,
                            body = body,
                            notificationId = 1002
                        )
                        result.success(posted)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun triggerVibration(type: String) {
        val vibrator = getDeviceVibrator() ?: return
        if (!vibrator.hasVibrator()) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val effect = when (type) {
                "selection" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
                } else {
                    VibrationEffect.createOneShot(14, 120)
                }

                "light" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
                } else {
                    VibrationEffect.createOneShot(22, 160)
                }

                "success" -> VibrationEffect.createWaveform(
                    longArrayOf(0, 35, 55, 70),
                    intArrayOf(0, 175, 0, 235),
                    -1
                )

                "error" -> VibrationEffect.createWaveform(
                    longArrayOf(0, 70, 50, 95),
                    intArrayOf(0, 210, 0, 255),
                    -1
                )

                else -> VibrationEffect.createOneShot(20, VibrationEffect.DEFAULT_AMPLITUDE)
            }
            vibrator.vibrate(effect)
        } else {
            @Suppress("DEPRECATION")
            when (type) {
                "selection" -> vibrator.vibrate(14)
                "light" -> vibrator.vibrate(22)
                "success" -> vibrator.vibrate(longArrayOf(0, 35, 55, 70), -1)
                "error" -> vibrator.vibrate(longArrayOf(0, 70, 50, 95), -1)
                else -> vibrator.vibrate(20)
            }
        }
    }

    private fun getDeviceVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager =
                getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (StudyReminderHelper.hasNotificationPermission(this)) {
            result.success(true)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pendingPermissionResult?.success(false)
            pendingPermissionResult = result
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                notificationPermissionRequestCode
            )
        } else {
            result.success(false)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notificationPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }
}
