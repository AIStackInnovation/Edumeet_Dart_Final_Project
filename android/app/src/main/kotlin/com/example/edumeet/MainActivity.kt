package com.example.edumeet

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.example.edumeet/screen_share"
    private var methodChannel: MethodChannel? = null

    private val leaveReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == MeetingService.BROADCAST_LEAVE) {
                methodChannel?.invokeMethod("leaveMeeting", null)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startScreenShareService" -> {
                    ScreenShareService.start(this)
                    result.success(null)
                }
                "stopScreenShareService" -> {
                    ScreenShareService.stop(this)
                    result.success(null)
                }
                "startMeetingService" -> {
                    MeetingService.start(this)
                    result.success(null)
                }
                "stopMeetingService" -> {
                    MeetingService.stop(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Register the BroadcastReceiver to receive the "Leave" button click event from MeetingService
        val filter = IntentFilter(MeetingService.BROADCAST_LEAVE)
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(leaveReceiver, filter, RECEIVER_EXPORTED)
        } else {
            registerReceiver(leaveReceiver, filter)
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(leaveReceiver)
        } catch (e: Exception) {}
    }
}
