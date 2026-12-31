package io.github.arrclient.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var documents: SetupDocuments? = null
    private var shortcuts: ShortcutIntents? = null
    private var widget: WidgetIntents? = null
    private var restored = false
    private val lock = AppLockWindow(this)

    private var incoming: IncomingShare? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        restored = savedInstanceState != null
        lock.secure()
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        shortcuts?.onNewIntent(intent)
        widget?.onNewIntent(intent)
        incoming?.arrived(intent)
    }

    override fun onStart() {
        lock.onStart()
        super.onStart()
    }

    override fun onStop() {
        lock.onStop()
        super.onStop()
    }

    override fun getInitialRoute(): String? = null

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.opaque

    override fun shouldDestroyEngineWithHost(): Boolean = true

    @Deprecated("FlutterFragmentActivity passes results on to plugins this way")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (documents?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        lock.attach(flutterEngine.dartExecutor.binaryMessenger)
        incoming = IncomingShare(flutterEngine.dartExecutor.binaryMessenger, intent, restored)
        documents = SetupDocuments(this, flutterEngine.dartExecutor.binaryMessenger)
        shortcuts = ShortcutIntents(
            flutterEngine.dartExecutor.binaryMessenger,
            restored,
            intent,
        )
        widget = WidgetIntents(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
            restored,
            intent,
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.arrclient.app/share")
            .setMethodCallHandler { call, result ->
                val text = call.arguments as? String
                if (call.method == "shareText" && text != null) {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, text)
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
