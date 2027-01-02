package com.kulmis.dugsisare

import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Links that open the app (/i/CODE and /e/SUBJECT/EXAM), and what Google Play kept of the link before the install. */
class InviteLinks(private val context: Context, messenger: BinaryMessenger, start: Intent?) {
    private val channel = MethodChannel(messenger, "com.kulmis.dugsisare/invites")
    private var first: String? = linkOf(start)

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "initialLink" -> {
                    result.success(first)
                    first = null
                }
                "referrer" -> referrer(result)
                "phone" -> result.success(
                    Settings.Secure.getString(context.contentResolver, Settings.Secure.ANDROID_ID),
                )
                "fromPlay" -> result.success(installer() == "com.android.vending")
                else -> result.notImplemented()
            }
        }
    }

    /** A link tapped while the app was open already. */
    fun opened(intent: Intent) {
        linkOf(intent)?.let { channel.invokeMethod("link", it) }
    }

    private fun linkOf(intent: Intent?): String? {
        // Opened again from the list of recent apps: Android sends the old link once more.
        if (intent?.action != Intent.ACTION_VIEW ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return null
        }
        val link = intent.dataString
        intent.data = null
        return link
    }

    private fun installer(): String? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            context.packageManager.getInstallSourceInfo(context.packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getInstallerPackageName(context.packageName)
        }
    } catch (e: Exception) {
        null
    }

    /** Null: Google Play did not answer, ask again another time. Empty: there is none. */
    private fun referrer(result: MethodChannel.Result) {
        var answered = false
        fun answer(value: String?) {
            if (answered) return
            answered = true
            result.success(value)
        }
        val client = InstallReferrerClient.newBuilder(context).build()
        try {
            client.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(code: Int) {
                    val value = when (code) {
                        InstallReferrerClient.InstallReferrerResponse.OK -> try {
                            client.installReferrer.installReferrer.orEmpty()
                        } catch (e: Exception) {
                            null
                        }
                        // A phone without Google Play will never know.
                        InstallReferrerClient.InstallReferrerResponse.FEATURE_NOT_SUPPORTED -> ""
                        else -> null
                    }
                    answer(value)
                    try {
                        client.endConnection()
                    } catch (e: Exception) {
                        // Closed already.
                    }
                }

                override fun onInstallReferrerServiceDisconnected() = answer(null)
            })
        } catch (e: Exception) {
            answer(null)
        }
    }
}
