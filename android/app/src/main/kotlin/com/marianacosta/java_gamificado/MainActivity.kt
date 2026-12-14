package com.marianacosta.java_gamificado

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "com.marianacosta.java_gamificado/backup"
        const val REQUEST_CODE = 601
        const val MAX_BACKUP_BYTES = 4 * 1024 * 1024
        const val BACKUP_NAME = "java_em_pratica_backup_v1.json"
    }

    private data class PendingDocument(
        val result: MethodChannel.Result,
        val export: ByteArray?,
    )

    private var pending: PendingDocument? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "export" -> {
                        val bytes = call.arguments as? ByteArray
                        if (bytes == null || bytes.size !in 1..MAX_BACKUP_BYTES) {
                            result.error("size", "O tamanho do backup é inválido.", null)
                        } else {
                            chooseDocument(result, bytes)
                        }
                    }
                    "import" -> chooseDocument(result, null)
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun chooseDocument(result: MethodChannel.Result, export: ByteArray?) {
        if (pending != null) {
            result.error("busy", "Já existe uma operação de backup em andamento.", null)
            return
        }
        val intent = Intent(
            if (export == null) Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT,
        ).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            if (export == null) {
                // Some document providers store JSON with a generic MIME type.
                type = "*/*"
            } else {
                type = "application/json"
                putExtra(Intent.EXTRA_TITLE, BACKUP_NAME)
            }
        }
        pending = PendingDocument(result, export)
        try {
            startActivityForResult(intent, REQUEST_CODE)
        } catch (_: android.content.ActivityNotFoundException) {
            pending = null
            result.error("picker", "O seletor de arquivos do Android não está disponível.", null)
        }
    }

    @Deprecated("Callback used by FlutterActivity for system file pickers")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_CODE) return
        val operation = pending ?: return
        if (resultCode != Activity.RESULT_OK) {
            pending = null
            operation.result.success(null)
            return
        }
        val uri = data?.data
        if (uri == null || uri.scheme != "content") {
            pending = null
            operation.result.error("uri", "O Android não retornou um arquivo válido.", null)
            return
        }
        Thread {
            try {
                val payload = operation.export
                val value: Any = if (payload != null) {
                    val stream = checkNotNull(contentResolver.openOutputStream(uri, "wt"))
                    stream.use { it.write(payload) }
                    true
                } else {
                    val stream = checkNotNull(contentResolver.openInputStream(uri))
                    stream.use {
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        var read = it.read(buffer)
                        while (read != -1) {
                            if (output.size() + read > MAX_BACKUP_BYTES) {
                                throw BackupTooLargeException()
                            }
                            output.write(buffer, 0, read)
                            read = it.read(buffer)
                        }
                        output.toByteArray()
                    }
                }
                finishOperation { operation.result.success(value) }
            } catch (_: BackupTooLargeException) {
                finishOperation { operation.result.error("size", "O backup excede 4 MiB.", null) }
            } catch (_: Exception) {
                finishOperation {
                    operation.result.error("io", "Não foi possível acessar o arquivo selecionado.", null)
                }
            }
        }.start()
    }

    private fun finishOperation(reply: () -> Unit) {
        runOnUiThread {
            pending = null
            reply()
        }
    }

    private class BackupTooLargeException : Exception()
}
