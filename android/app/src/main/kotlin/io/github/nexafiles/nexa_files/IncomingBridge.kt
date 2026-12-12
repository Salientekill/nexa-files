package io.github.nexafiles.nexa_files

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * "Abrir com Nexa Files": outros apps entregam um content:// que só vale enquanto a permissão
 * temporária existe. Copiamos para o cache do app e passamos o caminho ao Flutter.
 */
class IncomingBridge(private val activity: Activity, private val channel: MethodChannel) {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: String? = null
    private var dartReady = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Arquivo que abriu o app (início a frio); depois disso chegam por "incoming".
                "takeInitial" -> {
                    dartReady = true
                    result.success(pending)
                    pending = null
                }
                else -> result.notImplemented()
            }
        }
    }

    fun handle(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        io.execute {
            val path = runCatching { copyToCache(uri) }.getOrNull() ?: return@execute
            main.post {
                if (dartReady) channel.invokeMethod("incoming", path) else pending = path
            }
        }
    }

    private fun copyToCache(uri: Uri): String {
        if (uri.scheme == "file") return requireNotNull(uri.path) { "caminho ausente" }
        val dir = File(activity.cacheDir, "incoming").apply { mkdirs() }
        val target = File(dir, safeName(displayName(uri)))
        activity.contentResolver.openInputStream(uri).use { input ->
            requireNotNull(input) { "não foi possível ler o arquivo" }
            target.outputStream().use { input.copyTo(it) }
        }
        return target.absolutePath
    }

    private fun displayName(uri: Uri): String =
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        } ?: uri.lastPathSegment ?: "arquivo"

    // O nome vem de outro app: tira separadores para não escrever fora da pasta de cache.
    private fun safeName(name: String): String =
        name.substringAfterLast('/').substringAfterLast('\\').replace(Regex("[\\u0000-\\u001f]"), "")
            .ifBlank { "arquivo" }
            .let { if (it == "." || it == "..") "arquivo" else it }
}
