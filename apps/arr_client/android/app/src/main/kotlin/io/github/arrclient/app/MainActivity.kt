package io.github.arrclient.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var documents: SetupDocuments? = null

    // The activity is exported, so another app can start it with extras of its choosing. Neither a
    // route to open nor a window mode is taken from them: the app takes no links from outside
    // (research R19), and a window mode that Flutter does not know stops the app from starting.
    override fun getInitialRoute(): String? = null

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.opaque

    // Nor is whether the engine goes with the activity: an extra saying it does not would leave an
    // engine, and its memory and threads, behind each time the app is started and closed.
    override fun shouldDestroyEngineWithHost(): Boolean = true

    // Nor whether state is restored, which the app does not use, and which this extra could switch.
    override fun shouldRestoreAndSaveState(): Boolean = true

    @Deprecated("FlutterActivity has no activity result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (documents?.onActivityResult(requestCode, resultCode, data) == true) return
        // Those of plugins.
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        documents = SetupDocuments(this, flutterEngine.dartExecutor.binaryMessenger)
        // SystemTextSharer in lib/app/platform/text_sharer.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.arrclient.app/share")
            .setMethodCallHandler { call, result ->
                val text = call.arguments as? String
                if (call.method == "shareText" && text != null) {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, text)
                    // Always the chooser, so that the user picks the receiver each time.
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
