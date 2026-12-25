package pt.castroslabs.finance

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import androidx.exifinterface.media.ExifInterface
import com.google.android.gms.common.moduleinstall.ModuleInstall
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * What a receipt needs from Android (RF-FIN-77, 82, 83): whether the scanner can open, the pages of a
 * PDF as images, small images to keep, opening it in Google Drive, and deleting everything that a
 * reading leaves in the cache.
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
            "compress" -> run(result) { call.argument<List<String>>("paths")!!.map(::compress) }
            "newDraft" -> run(result) { drafts.mkdirs(); File(drafts, "${System.nanoTime()}.pdf").path }
            "openLink" -> openLink(call.argument<String>("link")!!, result)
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

    /** False when nothing on the phone opens it. */
    private fun openLink(link: String, result: MethodChannel.Result) {
        val view = Intent(Intent.ACTION_VIEW, Uri.parse(link)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        result.success(runCatching { context.startActivity(view) }.isSuccess)
    }

    /**
     * A page small enough to keep: at most 800 KB, upright, and without the place where it was taken
     * (RF-HUB-15). The width is what makes it readable: a long till receipt keeps its whole length.
     */
    private fun compress(path: String): Map<String, Any> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val shortest = minOf(bounds.outWidth, bounds.outHeight)
        val options = BitmapFactory.Options().apply { inSampleSize = maxOf(1, Integer.highestOneBit(maxOf(1, shortest / PAGE_WIDTH))) }
        val stored = requireNotNull(BitmapFactory.decodeFile(path, options))
        val turned = Matrix().apply {
            val exif = ExifInterface(path)
            if (exif.isFlipped) postScale(-1f, 1f)
            postRotate(exif.rotationDegrees.toFloat())
            val scale = PAGE_WIDTH.toFloat() / minOf(stored.width, stored.height)
            if (scale < 1) postScale(scale, scale)
        }
        var bitmap = Bitmap.createBitmap(stored, 0, 0, stored.width, stored.height, turned, true)
        while (true) {
            for (quality in 80 downTo 50 step 10) {
                val jpeg = ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it) }
                if (jpeg.size() <= MAX_BYTES) {
                    return mapOf("jpeg" to jpeg.toByteArray(), "width" to bitmap.width, "height" to bitmap.height)
                }
            }
            bitmap = Bitmap.createScaledBitmap(bitmap, bitmap.width * 4 / 5, bitmap.height * 4 / 5, true)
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

        /** 150 dots per inch in an A4 page. */
        const val PAGE_WIDTH = 1240
        const val MAX_BYTES = 800 * 1024
        val PICKED = Regex("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")
    }
}
