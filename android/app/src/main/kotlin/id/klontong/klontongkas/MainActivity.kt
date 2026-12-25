package id.klontong.klontongkas

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "id.klontong.klontongkas/report"
    private val simpanRequestCode = 47291
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingResult: MethodChannel.Result? = null
    private var pendingFileName: String? = null
    private var pendingContent: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveFile") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("BUSY", "Masih ada proses penyimpanan yang berjalan.", null)
                    return@setMethodCallHandler
                }
                val fileName = call.argument<String>("fileName") ?: "laporan.csv"
                val mimeType = call.argument<String>("mimeType") ?: "text/csv"
                val content = call.argument<String>("content") ?: ""
                pendingResult = result
                pendingFileName = fileName
                pendingContent = content.toByteArray(Charsets.UTF_8)
                try {
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = mimeType
                        putExtra(Intent.EXTRA_TITLE, fileName)
                    }
                    startActivityForResult(intent, simpanRequestCode)
                } catch (e: Exception) {
                    clearPending()
                    result.error(
                        "NO_PICKER",
                        e.message ?: "Tidak bisa membuka dialog simpan.",
                        null,
                    )
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != simpanRequestCode) return
        val result = pendingResult ?: return
        val uri: Uri? = data?.data
        val content = pendingContent
        val fileName = pendingFileName ?: "laporan.csv"
        if (resultCode != Activity.RESULT_OK || uri == null || content == null) {
            clearPending()
            result.success(null)
            return
        }
        ioExecutor.execute {
            try {
                val out = contentResolver.openOutputStream(uri)
                    ?: throw IllegalStateException("Tidak bisa membuka file tujuan.")
                out.use { stream ->
                    stream.write(content)
                    stream.flush()
                }
                mainHandler.post {
                    clearPending()
                    result.success(
                        mapOf("fileName" to fileName, "uri" to uri.toString()),
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    clearPending()
                    result.error(
                        "WRITE_FAILED",
                        e.message ?: "Gagal menulis file laporan.",
                        null,
                    )
                }
            }
        }
    }

    private fun clearPending() {
        pendingResult = null
        pendingFileName = null
        pendingContent = null
    }
}
