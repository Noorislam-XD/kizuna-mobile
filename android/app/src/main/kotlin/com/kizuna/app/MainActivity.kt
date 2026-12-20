package com.kizuna.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var bridge: AutoCloseable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // This class is only packaged in the Google Play variant.
        val type = try {
            Class.forName("com.kizuna.app.PlayBridge")
        } catch (_: ClassNotFoundException) {
            return
        }
        bridge = type.getConstructor(MainActivity::class.java, FlutterEngine::class.java)
            .newInstance(this, flutterEngine) as AutoCloseable
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        bridge?.close()
        bridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
