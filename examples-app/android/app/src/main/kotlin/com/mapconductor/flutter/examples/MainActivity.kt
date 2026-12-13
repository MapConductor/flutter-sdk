package com.mapconductor.flutter.examples

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun getInitialRoute(): String? =
        intent.getStringExtra("page")?.let { "/$it" } ?: super.getInitialRoute()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mapconductor.examples/directions")
            .setMethodCallHandler { call, result ->
                val uri = call.arguments as? String
                if (call.method != "open" || uri == null || !uri.startsWith("google.navigation:q=")) {
                    result.notImplemented()
                } else {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(uri)).setPackage("com.google.android.apps.maps"))
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        result.error("unavailable", "Google Maps is not installed", null)
                    }
                }
            }
    }
}
