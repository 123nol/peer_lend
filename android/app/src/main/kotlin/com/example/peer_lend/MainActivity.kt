// Generated with OpenAI Codex; student review and individual explanation pending.
package com.example.peer_lend

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "peer_lend/reminders")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permission" -> result.success(ReminderAlarms.permission(this))
                        "requestPermission" -> requestReminderPermission(result)
                        "ownsSchedule" -> {
                            val uid = call.arguments as? String
                                ?: throw IllegalArgumentException("Expected account")
                            result.success(ReminderAlarms.ownsSchedule(this, uid))
                        }
                        "replace" -> {
                            val times = call.argument<List<Number>>("times")
                                ?.map { it.toLong() }
                                ?: throw IllegalArgumentException("Expected trigger times")
                            val owner = call.argument<String>("owner")
                            require(times.isEmpty() || !owner.isNullOrBlank())
                            ReminderAlarms.replace(this, times, owner)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("reminders_unavailable", "Device reminders are unavailable.", null)
                }
            }
    }

    private fun requestReminderPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            if (permissionResult != null) {
                result.error("permission_pending", "Notification permission is pending.", null)
                return
            }
            permissionResult = result
            try {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REMINDER_PERMISSION)
            } catch (error: Exception) {
                permissionResult = null
                throw error
            }
        } else {
            result.success(ReminderAlarms.permission(this))
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REMINDER_PERMISSION) return
        val result = permissionResult
        permissionResult = null
        result?.success(ReminderAlarms.permission(this))
    }

    companion object {
        private const val REMINDER_PERMISSION = 7301
    }
}
