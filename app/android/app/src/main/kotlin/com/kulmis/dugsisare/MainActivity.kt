package com.kulmis.dugsisare

import android.content.Intent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var invites: InviteLinks? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        invites = InviteLinks(applicationContext, flutterEngine.dartExecutor.binaryMessenger, intent)
        // Screenshots are blocked only while a Premium file is open.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kulmis.dugsisare/secure")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        val notifications = OpenAppNotifications(applicationContext)
        notifications.createChannel()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kulmis.dugsisare/notifications")
            .setMethodCallHandler { call, result ->
                val id = call.argument<String>("id")
                if (call.method == "show" && id != null) {
                    result.success(
                        notifications.show(id, call.argument("title"), call.argument("body")),
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        invites?.opened(intent)
    }
}
