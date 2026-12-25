package pt.castroslabs.finance

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * FlutterFragmentActivity: required by local_auth (biometric lock, RF-FIN-74).
 * FLAG_SECURE is set before the first frame and never cleared in Finance (RF-FIN-75).
 */
class MainActivity : FlutterFragmentActivity() {
    private var receipts: ReceiptChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        receipts = ReceiptChannel(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        receipts?.dispose()
        receipts = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
