package id.klontong.klontongkas

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "id.klontong.klontongkas/report"
    private val simpanRequestCode = 47291
    private val bukaRequestCode = 47292
    private val batasUkuranFile = 10 * 1024 * 1024 // 10 MB
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingResult: MethodChannel.Result? = null
    private var pendingFileName: String? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveFile" && call.method != "pickFile") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("BUSY", "Masih ada proses file yang berjalan.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "saveFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "laporan"
                        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null) {
                            result.error("NO_DATA", "Isi file kosong.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        pendingFileName = fileName
                        pendingBytes = bytes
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
                    "pickFile" -> {
                        pendingResult = result
                        pendingFileName = null
                        pendingBytes = null
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(
                                    Intent.EXTRA_MIME_TYPES,
                                    arrayOf(
                                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                        "application/vnd.ms-excel",
                                    ),
                                )
                            }
                            startActivityForResult(intent, bukaRequestCode)
                        } catch (e: Exception) {
                            clearPending()
                            result.error(
                                "NO_PICKER",
                                e.message ?: "Tidak bisa membuka dialog pilih file.",
                                null,
                            )
                        }
                    }
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != simpanRequestCode && requestCode != bukaRequestCode) return
        val result = pendingResult ?: return
        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            clearPending()
            result.success(null)
            return
        }
        if (requestCode == simpanRequestCode) {
            val content = pendingBytes
            val fileName = pendingFileName ?: "laporan"
            if (content == null) {
                clearPending()
                result.error("NO_DATA", "Isi file kosong.", null)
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
                            e.message ?: "Gagal menulis file.",
                            null,
                        )
                    }
                }
            }
            return
        }

        // pickFile: baca isi file yang dipilih di latar belakang.
        val namaTampilan = queryDisplayName(uri)
        ioExecutor.execute {
            try {
                val bytes = readBytes(uri)
                mainHandler.post {
                    clearPending()
                    result.success(
                        mapOf(
                            "fileName" to (namaTampilan ?: uri.lastPathSegment ?: "data.xlsx"),
                            "bytes" to bytes,
                        ),
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    clearPending()
                    result.error(
                        "READ_FAILED",
                        e.message ?: "Gagal membaca file.",
                        null,
                    )
                }
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver
                .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (index >= 0) cursor.getString(index) else null
                    } else {
                        null
                    }
                }
        } catch (e: Exception) {
            null
        }
    }

    private fun readBytes(uri: Uri): ByteArray {
        val input = contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("Tidak bisa membuka file yang dipilih.")
        input.use { stream ->
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(16 * 1024)
            var total = 0
            while (true) {
                val read = stream.read(buffer)
                if (read <= 0) break
                total += read
                if (total > batasUkuranFile) {
                    throw IllegalStateException("Ukuran file terlalu besar (maksimal 10 MB).")
                }
                out.write(buffer, 0, read)
            }
            return out.toByteArray()
        }
    }

    private fun clearPending() {
        pendingResult = null
        pendingFileName = null
        pendingBytes = null
    }
}
