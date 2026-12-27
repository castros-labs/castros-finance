package pt.castroslabs.finance

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import com.google.android.gms.common.moduleinstall.ModuleInstall
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * What a receipt needs from Android (RF-FIN-77, 82, 83): whether the scanner can open, the pages of a
 * PDF as images, and deleting everything that a reading leaves in the cache.
 */
class ReceiptChannel(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "castros_finance/receipts")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val pages get() = File(context.cacheDir, "receipt_pages")

    /** Receipts of a form that was not saved yet. */
    private val drafts get() = File(context.cacheDir, "receipt_drafts")

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "canScan" -> canScan(result)
            "renderPdf" -> run(result) { renderPdf(File(call.argument<String>("path")!!), call.argument<Int>("maxPages")!!) }
            "newDraft" -> run(result) { drafts.mkdirs(); File(drafts, "${System.nanoTime()}.pdf").path }
            "clean" -> run(result) { clean(call.argument<Boolean>("drafts")!!); null }
            else -> result.notImplemented()
        }
    }

    /**
     * Google downloads the scanner the first time. Without a connection its screen says so and cannot
     * be left, not even with the back button, so it must not open.
     */
    private fun canScan(result: MethodChannel.Result) {
        val scanner = GmsDocumentScanning.getClient(GmsDocumentScannerOptions.Builder().build())
        ModuleInstall.getClient(context).areModulesAvailable(scanner)
            .addOnSuccessListener { result.success(it.areModulesAvailable() || isOnline()) }
            .addOnFailureListener { result.success(isOnline()) }
    }

    private fun isOnline(): Boolean {
        val connectivity = context.getSystemService(ConnectivityManager::class.java)
        val network = connectivity.getNetworkCapabilities(connectivity.activeNetwork)
        return network?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) ?: false
    }

    /** The message of a failure is not passed on: it can have the name of the file. */
    private fun run(result: MethodChannel.Result, work: () -> Any?) = worker.execute {
        val outcome = runCatching(work)
        main.post {
            outcome.fold({ result.success(it) }, { result.error("receipts", it.javaClass.simpleName, null) })
        }
    }

    private fun renderPdf(file: File, maxPages: Int): List<String> {
        pages.mkdirs()
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
            PdfRenderer(descriptor).use { pdf ->
                (0 until minOf(pdf.pageCount, maxPages)).map { index ->
                    pdf.openPage(index).use { page ->
                        val scale = LONGEST_SIDE.toFloat() / maxOf(page.width, page.height)
                        val width = (page.width * scale).toInt().coerceAtLeast(1)
                        val height = (page.height * scale).toInt().coerceAtLeast(1)
                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        bitmap.eraseColor(Color.WHITE)
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_PRINT)
                        val image = File(pages, "$index.jpg")
                        image.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it) }
                        bitmap.recycle()
                        image.path
                    }
                }
            }
        }
    }

    /** The scanner and the file picker leave their copies in folders of their own. */
    private fun clean(withDrafts: Boolean) {
        context.cacheDir.listFiles().orEmpty()
            .filter { it == pages || (withDrafts && it == drafts) || it.name.startsWith("mlkit_docscan") || PICKED.matches(it.name) }
            .forEach { it.deleteRecursively() }
    }

    private companion object {
        /** Enough for the small print and the QR code of an A4 page. */
        const val LONGEST_SIDE = 2400
        val PICKED = Regex("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")
    }
}
