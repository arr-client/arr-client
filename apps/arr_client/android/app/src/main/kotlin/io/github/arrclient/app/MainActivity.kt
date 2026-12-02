package io.github.arrclient.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// A FragmentActivity, which the system's authentication dialog needs.
class MainActivity : FlutterFragmentActivity() {
    private var documents: SetupDocuments? = null
    private val lock = AppLockWindow(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        // Secure before the first frame; Dart takes it off if app lock is not on.
        lock.secure()
        // Before the answer of a question asked before the activity was destroyed arrives.
        savedInstanceState?.let { lock.question.restore(it) }
        super.onCreate(savedInstanceState)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        lock.question.save(outState)
    }

    override fun onStart() {
        lock.onStart()
        super.onStart()
    }

    override fun onResume() {
        lock.onResume()
        super.onResume()
    }

    override fun onPause() {
        lock.onPause()
        super.onPause()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        lock.onWindowFocusChanged(hasFocus)
        super.onWindowFocusChanged(hasFocus)
    }

    override fun onStop() {
        lock.onStop()
        super.onStop()
    }

    // The activity is exported, so another app can start it with extras of its choosing. Neither a
    // route to open nor a transparent window, which would draw Flutter above the lock's cover, is
    // taken from them.
    override fun getInitialRoute(): String? = null

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.opaque

    // Nor is whether the engine goes with the activity: an extra saying it does not would leave an
    // engine, and its memory and threads, behind each time the app is started and closed.
    override fun shouldDestroyEngineWithHost(): Boolean = true

    @Deprecated("FlutterFragmentActivity passes results on to plugins this way")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (lock.question.onActivityResult(requestCode, resultCode, lock.onScreen)) return
        if (documents?.onActivityResult(requestCode, resultCode, data) == true) return
        // Those of plugins.
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        lock.attach(flutterEngine.dartExecutor.binaryMessenger)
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
