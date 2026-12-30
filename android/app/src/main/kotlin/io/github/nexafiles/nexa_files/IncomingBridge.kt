package io.github.nexafiles.nexa_files

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import androidx.core.content.IntentCompat
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Entradas vindas de outros apps:
 * - VIEW ("Abrir com Nexa") e SEND/SEND_MULTIPLE ("Salvar no Nexa"): o Dart recebe a lista (nome, tamanho)
 *   e pede "fetch", que copia em segundo plano, por stream, para o cache. O content:// só vale enquanto a
 *   permissão temporária existe; nunca a tornamos persistente.
 * - GET_CONTENT/OPEN_DOCUMENT: o Dart mostra o seletor e devolve os caminhos em "pickResult".
 */
class IncomingBridge(private val activity: Activity, private val channel: MethodChannel) {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: Any? = null
    private var dartReady = false
    private val cancelFetch = AtomicBoolean(false)
    private var picking = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Entrada que abriu o app (início a frio); depois disso chegam por "incoming".
                "takeInitial" -> {
                    dartReady = true
                    result.success(pending)
                    pending = null
                }
                "fetch" -> {
                    val uris = call.argument<List<String>>("uris").orEmpty().map(Uri::parse)
                    cancelFetch.set(false)
                    io.execute {
                        val out = runCatching { fetch(uris) }
                        main.post {
                            out.fold(
                                { result.success(it) },
                                { result.error("fetch_failed", it.message ?: "não foi possível ler o arquivo", null) },
                            )
                        }
                    }
                }
                "cancelFetch" -> {
                    cancelFetch.set(true)
                    result.success(null)
                }
                "pickResult" -> {
                    result.success(null)
                    finishPick(call.argument<List<String>>("paths").orEmpty())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun deliver(msg: Any) {
        if (dartReady) channel.invokeMethod("incoming", msg) else pending = msg
    }

    fun handle(intent: Intent?) {
        when (intent?.action) {
            ACTION_OPEN_PATH -> openPath(intent)
            // Atalhos estáticos (res/xml/shortcuts.xml): só abrem telas do app; o Dart aceita uma lista fixa.
            // Os de TRUSTED_TARGETS ligam o servidor ou a câmera: só com a senha que o próprio Nexa põe no pedido.
            ACTION_SHORTCUT -> intent.getStringExtra(EXTRA_TARGET)?.let {
                if (it !in TRUSTED_TARGETS || trusted(intent)) deliver(TARGET_PREFIX + it)
            }
            Intent.ACTION_VIEW -> view(intent)
            Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE -> share(intent)
            Intent.ACTION_GET_CONTENT, Intent.ACTION_OPEN_DOCUMENT -> pick(intent)
        }
    }

    // Atalho fixado na tela inicial ("Adicionar à tela inicial"): abre a pasta/arquivo no app.
    private fun openPath(intent: Intent) {
        // A activity é exportada: sem o token deste aparelho, qualquer app poderia nos fazer abrir arquivos.
        if (!trusted(intent)) return
        val path = intent.getStringExtra(EXTRA_PATH) ?: return
        deliver(SHORTCUT_PREFIX + path)
    }

    private fun trusted(intent: Intent): Boolean {
        val token = intent.getStringExtra(EXTRA_TOKEN) ?: return false
        return java.security.MessageDigest.isEqual(token.toByteArray(), shortcutToken(activity).toByteArray())
    }

    private fun view(intent: Intent) {
        val uri = intent.data ?: return
        if (uri.scheme == "file") {
            // file:// só do armazenamento compartilhado; o Dart ainda confere se está dentro de um volume.
            val path = uri.path?.let { runCatching { File(it).canonicalPath }.getOrNull() } ?: return
            if (isSharedStorage(path)) deliver(VIEW_PREFIX + path)
            return
        }
        if (intent.resolveType(activity) in FOLDER_MIMES) {
            // Pasta via content://: só a do armazenamento externo vira caminho; não há o que copiar.
            externalStoragePath(uri)?.let { if (isSharedStorage(it)) deliver(VIEW_PREFIX + it) }
            return
        }
        if (!isAcceptable(uri)) return deliver(mapOf("kind" to "refused")) // calado, pareceria que o app só abriu o início
        describeAndDeliver("view", listOf(uri), null, null)
    }

    /** content://com.android.externalstorage.documents/(tree|document)/primary:Pasta → /storage/emulated/0/Pasta. */
    private fun externalStoragePath(uri: Uri): String? {
        if (uri.authority != "com.android.externalstorage.documents") return null
        val id = runCatching { DocumentsContract.getDocumentId(uri) }
            .recoverCatching { DocumentsContract.getTreeDocumentId(uri) }.getOrNull() ?: return null
        val volume = id.substringBefore(':', "").ifEmpty { return null }
        val base = if (volume == "primary") "/storage/emulated/0" else "/storage/$volume"
        return runCatching { File(base, id.substringAfter(':')).canonicalPath }.getOrNull()
    }

    private fun share(intent: Intent) {
        val uris = if (intent.action == Intent.ACTION_SEND) {
            listOfNotNull(IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java))
        } else {
            IntentCompat.getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java).orEmpty()
        }
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
        describeAndDeliver("share", uris.filter(::isAcceptable), text, subject)
    }

    private fun describeAndDeliver(kind: String, uris: List<Uri>, text: String?, subject: String?) {
        io.execute {
            val items = uris.map { uri ->
                mapOf(
                    "uri" to uri.toString(),
                    "name" to incomingName(uri),
                    "size" to (runCatching { size(uri) }.getOrNull() ?: -1L),
                    "mime" to runCatching { activity.contentResolver.getType(uri) }.getOrNull(),
                )
            }
            val msg = mapOf("kind" to kind, "items" to items, "text" to text, "subject" to subject)
            main.post { deliver(msg) }
        }
    }

    private fun pick(intent: Intent) {
        picking = true
        val mimes = intent.getStringArrayExtra(Intent.EXTRA_MIME_TYPES)?.filterNotNull()?.takeIf { it.isNotEmpty() }
            ?: listOf(intent.type ?: "*/*")
        deliver(
            mapOf(
                "kind" to "pick",
                "mimes" to mimes,
                "multiple" to intent.getBooleanExtra(Intent.EXTRA_ALLOW_MULTIPLE, false),
            ),
        )
    }

    /** Devolve ao app que pediu os arquivos escolhidos como content:// do nosso FileProvider (só leitura). */
    private fun finishPick(paths: List<String>) {
        if (!picking) return
        val uris = paths.mapNotNull { p ->
            val file = File(p)
            val canonical = runCatching { file.canonicalPath }.getOrNull() ?: return@mapNotNull null
            if (!file.isFile || !isSharedStorage(canonical)) return@mapNotNull null
            runCatching { FileProvider.getUriForFile(activity, activity.packageName + ".files", file) }.getOrNull()
        }
        if (uris.isEmpty()) {
            activity.setResult(Activity.RESULT_CANCELED)
        } else {
            // Como o DocumentsUI: um arquivo vai em data; vários só no ClipData (o Chrome ignora o clip se houver data).
            val data = Intent().addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (uris.size == 1) {
                data.data = uris.first()
            } else {
                data.clipData = ClipData.newRawUri(null, uris.first()).apply {
                    uris.drop(1).forEach { addItem(ClipData.Item(it)) }
                }
            }
            activity.setResult(Activity.RESULT_OK, data)
        }
        activity.finish()
    }

    /** Armazenamento compartilhado (/storage/...), fora das pastas privadas deste app em Android/data e obb. */
    private fun isSharedStorage(canonical: String): Boolean = canonical.startsWith("/storage/") &&
        !canonical.contains("/Android/data/${activity.packageName}") &&
        !canonical.contains("/Android/obb/${activity.packageName}")

    /**
     * Só content:// de OUTROS apps. Um file:// ou um content:// dos provedores deste app deixaria
     * outro app nos fazer abrir (e, via "Salvar cópia", publicar em Downloads) arquivos privados nossos.
     */
    private fun isAcceptable(uri: Uri): Boolean {
        if (uri.scheme != "content") return false
        // "95@autoridade" vem de um app clonado ou do perfil de trabalho. O ContentResolver tira o número antes de achar
        // o provedor; aqui também, senão "0@" na frente da nossa autoridade passaria pela conferência abaixo.
        val authority = uri.authority?.substringAfterLast('@')?.ifEmpty { null } ?: return false
        // As nossas autoridades são "<applicationId>.files"/".stickers": barrar pelo prefixo, sem depender
        // de resolver o provider. Exigir resolveContentProvider != null descartava em silêncio o "Abrir com"
        // de apps cujo FileProvider não é exportado (WhatsApp, Telegram…): o provider não resolve para
        // outro app, mas a permissão temporária do intent é justamente o que autoriza a leitura.
        // Caixa baixa na comparação: autoridade é insensível a caixa para o ContentResolver em
        // algumas versões, e "IO.GITHUB...files" não pode escapar do prefixo.
        val own = activity.packageName.lowercase()
        val auth = authority.lowercase()
        if (auth == own || auth.startsWith("$own.")) return false
        val provider = activity.packageManager.resolveContentProvider(authority, 0)
        return provider == null ||
            (provider.packageName != activity.packageName &&
                provider.applicationInfo?.uid != android.os.Process.myUid())
    }

    /** Copia por stream (64 KB por vez) para uma pasta nova do cache; cancelável. Retorna os caminhos. */
    private fun fetch(uris: List<Uri>): List<String> {
        val root = File(activity.cacheDir, "incoming").apply { mkdirs() }
        // Recebidos de mais de um dia: o cache não é lugar de guardar ("Salvar" já moveu o que interessava).
        val old = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
        root.listFiles()?.filter { it.lastModified() < old }?.forEach { it.deleteRecursively() }
        val dir = File(root, System.nanoTime().toString()).apply { mkdirs() }
        return uris.map { uri ->
            try {
                require(isAcceptable(uri)) { "origem não permitida" }
                val target = uniqueFile(dir, incomingName(uri))
                activity.contentResolver.openInputStream(uri).use { input ->
                    requireNotNull(input) { "não foi possível ler o arquivo" }
                    target.outputStream().use { out ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            if (cancelFetch.get()) throw java.util.concurrent.CancellationException("cancelado")
                            val n = input.read(buf)
                            if (n < 0) break
                            out.write(buf, 0, n)
                        }
                    }
                }
                target.absolutePath
            } catch (e: Throwable) {
                dir.deleteRecursively() // cópia parcial não fica para trás
                throw e
            }
        }
    }

    private fun uniqueFile(dir: File, name: String): File {
        val dot = name.lastIndexOf('.')
        val stem = if (dot > 0) name.substring(0, dot) else name
        val ext = if (dot > 0) name.substring(dot) else ""
        var f = File(dir, name)
        var i = 1
        while (f.exists()) f = File(dir, "$stem (${i++})$ext")
        return f
    }

    private fun size(uri: Uri): Long? =
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else null
        }

    // A consulta pode lançar em provider próprio de outro app (coluna desconhecida, permissão só de
    // leitura do stream): sem o runCatching a exceção matava a entrega e o app abria na tela inicial,
    // sem abrir o arquivo nem avisar nada.
    private fun displayName(uri: Uri): String =
        runCatching {
            activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        }.getOrNull() ?: uri.lastPathSegment ?: "arquivo"

    /**
     * Nome seguro para a cópia no cache. Sem extensão no nome (provider que devolve só o id do
     * documento), completa pelo mime: é a extensão que decide o visualizador no Dart — um
     * "cases" de application/javascript tem que virar "cases.js" para abrir no editor de código.
     */
    private fun incomingName(uri: Uri): String {
        val name = safeName(displayName(uri)).trimEnd('.').ifBlank { "arquivo" }
        // Mesma regra do extensionOf do Dart: ponto inicial (".js") ou final ("cases.") não é extensão.
        if (name.lastIndexOf('.') > 0) return name
        // getType pode vir com parâmetro ("text/plain; charset=utf-8"): o MimeTypeMap só casa o tipo puro.
        val mime = runCatching { activity.contentResolver.getType(uri) }.getOrNull()
            ?.substringBefore(';')?.trim()?.lowercase() ?: return name
        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: return name
        return "$name.$ext"
    }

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
        const val VIEW_PREFIX = "nexa-view:"
        const val ACTION_SHORTCUT = "io.github.nexafiles.SHORTCUT"
        const val EXTRA_TARGET = "target"
        private val TRUSTED_TARGETS = setOf("pc", "scan")
        const val TARGET_PREFIX = "nexa-target:"
        val FOLDER_MIMES = setOf("resource/folder", "inode/directory", "vnd.android.document/directory")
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
