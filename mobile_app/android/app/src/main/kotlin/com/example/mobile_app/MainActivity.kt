package com.example.mobile_app

import android.content.Intent
import android.net.VpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.firebarrier.vpn/control"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "startVPN") {
                val intent = VpnService.prepare(this)
                if (intent != null) {
                    startActivityForResult(intent, 0)
                } else {
                    onActivityResult(0, -1, null)
                }
                result.success("VPN Start Requested")
            } else if (call.method == "stopVPN") {
                val intent = Intent(this, FireBarrierVpnService::class.java)
                intent.action = "STOP"
                startService(intent)
                result.success("VPN Stopped")
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == 0 && resultCode == -1) { // RESULT_OK = -1
            val intent = Intent(this, FireBarrierVpnService::class.java)
            startService(intent)
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
