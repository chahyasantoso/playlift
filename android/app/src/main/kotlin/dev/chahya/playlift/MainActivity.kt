package dev.chahya.playlift

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Asked by RealPhone (lib/src/state/phone.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "playlift/workout")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "away" -> WorkoutService.start(applicationContext, call.arguments(), result::success)
                    "back" -> {
                        WorkoutService.stop(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
