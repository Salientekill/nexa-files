package io.github.nexafiles.nexa_files

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.provider.DocumentsContract.Document
import android.webkit.MimeTypeMap
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Android/data e Android/obb no Android 11+: o "Acesso a todos os arquivos" não lista essas pastas. O jeito sem
 * root/Shizuku (o mesmo do ZArchiver) é o usuário liberar a pasta no seletor do sistema; a permissão fica guardada.
 * Os ids de documento do armazenamento externo são o caminho ("primary:Android/data/pacote"): o Dart monta os ids.
 * [tree] = id da pasta liberada; [doc] = id do item dentro dela.
 */
class SafBridge(private val activity: ComponentActivity) : MethodChannel.MethodCallHandler {
    private val io = Executors.newSingleThreadExecutor()

    // Downloads pelo Wi-Fi/FTP: fila própria, para uma cópia grande em [io] não parar quem já está baixando.
    private val reads = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val resolver get() = activity.contentResolver
    private var pending: MethodChannel.Result? = null

    // Registrado na criação da Activity (o Android exige antes do onStart).
    private val picker = activity.registerForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri ->
        val result = pending ?: return@registerForActivityResult
        pending = null
        if (uri == null || uri.authority != AUTHORITY) return@registerForActivityResult result.success(null)
        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        runCatching { resolver.takePersistableUriPermission(uri, flags) }
            .onFailure { return@registerForActivityResult result.error("saf", it.message, null) }
        result.success(DocumentsContract.getTreeDocumentId(uri))
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val tree = call.argument<String>("tree")
        val doc = call.argument<String>("doc")
        when (call.method) {
            "grants" -> result.success(
                resolver.persistedUriPermissions
                    .filter { it.uri.authority == AUTHORITY && it.isWritePermission }
                    .mapNotNull { runCatching { DocumentsContract.getTreeDocumentId(it.uri) }.getOrNull() },
            )
            "request" -> {
                pending?.success(null) // um pedido por vez: o anterior fica sem resposta
                pending = result
                picker.launch(doc?.let { DocumentsContract.buildDocumentUri(AUTHORITY, it) })
            }
            "appFolders" -> background(result) {
                val root = File(need(call.argument<String>("root")))
                activity.packageManager.getInstalledApplications(0).map { it.packageName }.filter { folderExists(File(root, it)) }
            }
            "list" -> background(result) { list(need(tree), need(doc)) }
            "stat" -> background(result) { stat(need(tree), need(doc)) }
            "read" -> background(result, reads) {
                // Inteiros do Dart chegam como Int ou Long, conforme o valor.
                val offset = need(call.argument<Number>("offset")).toLong()
                read(need(tree), need(doc), offset, need(call.argument<Int>("length")))
            }
            "delete" -> background(result) {
                check(DocumentsContract.deleteDocument(resolver, uriOf(need(tree), need(doc)))) { "falha ao apagar" }
            }
            "rename" -> background(result) {
                val renamed = DocumentsContract.renameDocument(resolver, uriOf(need(tree), need(doc)), need(call.argument<String>("name")))
                renamed?.let(DocumentsContract::getDocumentId) ?: need(doc)
            }
            "create" -> background(result) {
                val name = need(call.argument<String>("name"))
                val mime = if (call.argument<Boolean>("dir") == true) Document.MIME_TYPE_DIR else mimeOf(name)
                create(need(tree), need(doc), name, mime)
            }
            "copyOut" -> background(result) { copyOut(need(tree), need(doc), File(need(call.argument<String>("dest")))) }
            "copyIn" -> background(result) {
                copyIn(need(tree), need(doc), File(need(call.argument<String>("src"))), need(call.argument<String>("name")))
            }
            else -> result.notImplemented()
        }
    }

    /**
     * A pasta de um app em Android/data|obb existe? Sem permissão o stat dá "não existe" para todas. O mkdir
     * diferencia (testado no Android 15): ENOENT/EEXIST se existe, EACCES se não. Se o mkdir criar, desfaz na hora.
     */
    private fun folderExists(dir: File): Boolean {
        if (dir.isDirectory) return true
        return try {
            Os.mkdir(dir.path, "770".toInt(8))
            Os.remove(dir.path)
            false
        } catch (e: ErrnoException) {
            e.errno == OsConstants.ENOENT || e.errno == OsConstants.EEXIST
        }
    }

    private fun <T> need(v: T?): T = requireNotNull(v) { "argumento ausente" }

    private fun treeUri(tree: String): Uri = DocumentsContract.buildTreeDocumentUri(AUTHORITY, tree)

    private fun uriOf(tree: String, doc: String): Uri = DocumentsContract.buildDocumentUriUsingTree(treeUri(tree), doc)

    private data class Child(val id: String, val name: String, val dir: Boolean, val size: Long, val modified: Long)

    private fun children(tree: String, doc: String): List<Child> {
        val uri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri(tree), doc)
        val cols = arrayOf(
            Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
            Document.COLUMN_SIZE, Document.COLUMN_LAST_MODIFIED,
        )
        val cursor = checkNotNull(resolver.query(uri, cols, null, null, null)) { "sem acesso" }
        return cursor.use { c ->
            buildList {
                while (c.moveToNext()) {
                    add(Child(c.getString(0), c.getString(1), c.getString(2) == Document.MIME_TYPE_DIR, c.getLong(3), c.getLong(4)))
                }
            }
        }
    }

    private fun list(tree: String, doc: String): List<Map<String, Any>> = children(tree, doc).map {
        mapOf("name" to it.name, "dir" to it.dir, "size" to it.size, "modified" to it.modified)
    }

    /** Tipo, tamanho e data, ou null se não existe. O stat comum diz "não existe" para tudo em Android/data|obb. */
    private fun stat(tree: String, doc: String): Map<String, Any>? = runCatching {
        val cols = arrayOf(Document.COLUMN_MIME_TYPE, Document.COLUMN_SIZE, Document.COLUMN_LAST_MODIFIED)
        resolver.query(uriOf(tree, doc), cols, null, null, null)?.use {
            if (!it.moveToFirst()) return@use null
            mapOf("dir" to (it.getString(0) == Document.MIME_TYPE_DIR), "size" to it.getLong(1), "modified" to it.getLong(2))
        }
    }.getOrNull()

    private fun isDir(tree: String, doc: String): Boolean = stat(tree, doc)?.get("dir") == true

    /** Até [length] bytes a partir de [offset]; só devolve menos que [length] no fim do arquivo. */
    private fun read(tree: String, doc: String, offset: Long, length: Int): ByteArray {
        val fd = checkNotNull(resolver.openFileDescriptor(uriOf(tree, doc), "r")) { "sem acesso" }
        return ParcelFileDescriptor.AutoCloseInputStream(fd).use { input ->
            input.channel.position(offset)
            val buf = ByteArray(length)
            var n = 0
            while (n < length) {
                val r = input.read(buf, n, length - n)
                if (r < 0) break
                n += r
            }
            if (n == length) buf else buf.copyOf(n)
        }
    }

    private fun create(tree: String, parent: String, name: String, mime: String): String {
        val made = checkNotNull(DocumentsContract.createDocument(resolver, uriOf(tree, parent), mime, name)) { "falha ao criar $name" }
        return DocumentsContract.getDocumentId(made)
    }

    private fun mimeOf(name: String): String =
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase())
            ?: "application/octet-stream"

    // shortcut: cópia sem progresso nem cancelamento no meio; melhorar se arquivos grandes em Android/data forem comuns.
    /** Copia o documento (arquivo ou pasta) para [dest], que não deve existir. Devolve os bytes copiados. */
    private fun copyOut(tree: String, doc: String, dest: File): Long {
        if (!isDir(tree, doc)) {
            return pipe(checkNotNull(resolver.openInputStream(uriOf(tree, doc))) { "sem acesso" }, FileOutputStream(dest))
        }
        check(dest.mkdirs() || dest.isDirectory) { "falha ao criar ${dest.path}" }
        return children(tree, doc).sumOf { copyOut(tree, it.id, File(dest, it.name)) }
    }

    /** Copia [src] (arquivo ou pasta) para dentro de [parent] com o nome [name]. Devolve os bytes copiados. */
    private fun copyIn(tree: String, parent: String, src: File, name: String): Long {
        // Links não são seguidos (como na cópia comum do Dart): um link para a pasta de cima copiaria sem fim.
        if (OsConstants.S_ISLNK(Os.lstat(src.path).st_mode)) return 0
        if (src.isDirectory) {
            val dir = create(tree, parent, name, Document.MIME_TYPE_DIR)
            return src.listFiles().orEmpty().sumOf { copyIn(tree, dir, it, it.name) }
        }
        val doc = create(tree, parent, name, mimeOf(name))
        return pipe(FileInputStream(src), checkNotNull(resolver.openOutputStream(uriOf(tree, doc), "w")) { "sem acesso" })
    }

    private fun pipe(input: InputStream, output: OutputStream): Long = input.use { i -> output.use { o -> i.copyTo(o) } }

    private fun background(result: MethodChannel.Result, on: ExecutorService = io, work: () -> Any?) {
        on.execute {
            val outcome = runCatching(work)
            main.post {
                outcome.fold(
                    onSuccess = { result.success(if (it is Unit) null else it) },
                    onFailure = { result.error("saf", it.message, null) },
                )
            }
        }
    }

    fun dispose() {
        io.shutdown()
        reads.shutdown()
    }

    companion object {
        const val AUTHORITY = "com.android.externalstorage.documents"
    }
}
