package com.example.kariyer_app

import android.app.Activity
import android.content.Intent
import android.database.Cursor
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "karina/files"
    private var pendingFileResult: MethodChannel.Result? = null
    private val pickDocumentsRequest = 4107

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "openUrl") {
                    val value = call.argument<String>("url")
                    val uri = runCatching { Uri.parse(value) }.getOrNull()
                    if (uri == null || (uri.scheme != "http" && uri.scheme != "https")) {
                        result.error("invalid_url", "Bağlantı geçerli değil.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("cannot_open_url", "Belge açılamadı.", error.message)
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "pickDocuments") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingFileResult != null) {
                    result.error("picker_busy", "Dosya seçici zaten açık.", null)
                    return@setMethodCallHandler
                }
                pendingFileResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                        "application/pdf",
                        "application/msword",
                        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                        "text/plain",
                        "text/csv",
                    ))
                    putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                try {
                    startActivityForResult(intent, pickDocumentsRequest)
                } catch (error: Exception) {
                    pendingFileResult = null
                    result.error("picker_unavailable", "Dosya seçici açılamadı.", error.message)
                }
            }
    }

    @Deprecated("Android document picker result callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickDocumentsRequest) return
        val result = pendingFileResult ?: return
        pendingFileResult = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }

        try {
            val uris = mutableListOf<Uri>()
            data.clipData?.let { clip ->
                for (index in 0 until clip.itemCount) uris.add(clip.getItemAt(index).uri)
            } ?: data.data?.let(uris::add)
            val files = uris.take(5).map { uri ->
                val name = queryName(uri) ?: "belge"
                val size = contentResolver.openFileDescriptor(uri, "r")?.use { it.statSize } ?: -1L
                if (size > 10L * 1024L * 1024L) {
                    throw IllegalArgumentException("Her belge en fazla 10 MB olabilir.")
                }
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    ?: throw IllegalStateException("Dosya okunamadı.")
                mapOf(
                    "name" to name,
                    "mimeType" to (contentResolver.getType(uri) ?: "application/octet-stream"),
                    "bytes" to Base64.encodeToString(bytes, Base64.NO_WRAP),
                )
            }
            result.success(files)
        } catch (error: Exception) {
            result.error("file_read_failed", "Seçilen belge okunamadı.", error.message)
        }
    }

    private fun queryName(uri: Uri): String? {
        var cursor: Cursor? = null
        return try {
            cursor = contentResolver.query(uri, null, null, null, null)
            if (cursor?.moveToFirst() == true) {
                val column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (column >= 0) cursor.getString(column) else null
            } else null
        } finally {
            cursor?.close()
        }
    }
}
