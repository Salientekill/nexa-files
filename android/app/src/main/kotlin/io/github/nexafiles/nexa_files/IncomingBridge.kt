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
        // Atalho fixado na tela inicial ("Adicionar à tela inicial"): abre a pasta/arquivo no app.
        if (intent?.action == ACTION_OPEN_PATH) {
            // A activity é exportada: sem o token deste aparelho, qualquer app poderia nos fazer abrir arquivos.
            val token = intent.getStringExtra(EXTRA_TOKEN) ?: return
            if (!java.security.MessageDigest.isEqual(token.toByteArray(), shortcutToken(activity).toByteArray())) return
            val path = intent.getStringExtra(EXTRA_PATH) ?: return
            val msg = SHORTCUT_PREFIX + path
            if (dartReady) channel.invokeMethod("incoming", msg) else pending = msg
            return
        }
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        if (!isAcceptable(uri)) return
        io.execute {
            val path = runCatching { copyToCache(uri) }.getOrNull() ?: return@execute
            main.post {
                if (dartReady) channel.invokeMethod("incoming", path) else pending = path
            }
        }
    }

    /**
     * Só content:// de OUTROS apps. Um file:// ou um content:// dos provedores deste app deixaria
     * outro app nos fazer abrir (e, via "Salvar cópia", publicar em Downloads) arquivos privados nossos.
     */
    private fun isAcceptable(uri: Uri): Boolean {
        if (uri.scheme != "content") return false
        val authority = uri.authority ?: return false
        // "0@autoridade" (prefixo de usuário) é removido pelo ContentResolver mas não por resolveContentProvider.
        if ('@' in authority) return false
        val provider = activity.packageManager.resolveContentProvider(authority, 0) ?: return false
        return provider.packageName != activity.packageName &&
            provider.applicationInfo?.uid != android.os.Process.myUid()
    }

    private fun copyToCache(uri: Uri): String {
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

    companion object {
        const val ACTION_OPEN_PATH = "io.github.nexafiles.OPEN_PATH"
        const val EXTRA_PATH = "path"
        const val EXTRA_TOKEN = "token"
        const val SHORTCUT_PREFIX = "nexa-open:"
    }
}

/** Segredo aleatório por instalação, gravado nos atalhos fixados pelo próprio app. */
fun shortcutToken(context: android.content.Context): String {
    val prefs = context.getSharedPreferences("nexa_shortcuts", android.content.Context.MODE_PRIVATE)
    prefs.getString("token", null)?.let { return it }
    val bytes = ByteArray(24).also { java.security.SecureRandom().nextBytes(it) }
    val token = android.util.Base64.encodeToString(bytes, android.util.Base64.NO_WRAP or android.util.Base64.URL_SAFE)
    prefs.edit().putString("token", token).apply()
    return token
}
