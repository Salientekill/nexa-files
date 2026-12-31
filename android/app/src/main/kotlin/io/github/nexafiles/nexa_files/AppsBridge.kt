package io.github.nexafiles.nexa_files

import android.app.Activity
import android.app.AppOpsManager
import android.app.admin.DevicePolicyManager
import android.app.usage.StorageStatsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.media.MediaMetadataRetriever
import android.media.ThumbnailUtils
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import android.view.inputmethod.InputMethodManager
import android.webkit.MimeTypeMap
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.storage.StorageManager
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingDeque
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/** Gerenciador de apps: lista, ícones e ações que só o Android sabe fazer. */
class AppsBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val io = Executors.newSingleThreadExecutor()
    // Prévia ao arrastar a barra do vídeo: uma thread só, um quadro por vez.
    private val frameRunner = Executors.newSingleThreadExecutor()

    // Ler um .apk grande leva segundos: fora da fila dos ícones e tamanhos, e vários de uma vez.
    private val apkReaders = Executors.newFixedThreadPool(4)
    // Miniaturas de vídeo/música/APK: pool próprio para não esperar atrás da lista de apps.
    private val thumbs = ThumbQueue()
    private val main = Handler(Looper.getMainLooper())
    private val pm: PackageManager get() = activity.packageManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("package")
        when (call.method) {
            // Listar e desenhar ícones é lento com centenas de apps: fora da thread principal.
            "list" -> background(result) { listApps() }
            "icon" -> background(result) { pkg?.let(::iconPng) }
            "thumb" -> {
                val path = requireNotNull(call.argument<String>("path"))
                val kind = call.argument<String>("kind") ?: ""
                val size = call.argument<Int>("size") ?: 192
                thumbs.submit({ reply(result, runCatching { thumb(path, kind, size) }) }) {
                    main.post { result.error(THUMB_DROPPED, "fila de miniaturas cheia", null) }
                }
            }
            // Modo desenvolvedor: as últimas linhas do logcat deste processo (mdk, MediaCodec, erros nativos).
            "logcat" -> background(result) {
                ProcessBuilder("logcat", "-d", "-t", "4000", "--pid", android.os.Process.myPid().toString())
                    .redirectErrorStream(true).start().inputStream.bufferedReader().use { it.readText() }
            }
            "videoLength" -> background(result) { videoLength(requireNotNull(call.argument<String>("path"))) }
            "frameAt" -> background(result, frameRunner) {
                frameAt(
                    requireNotNull(call.argument<String>("path")),
                    call.argument<Number>("ms")?.toLong() ?: 0L,
                    call.argument<Int>("size") ?: 240,
                )
            }
            "pinShortcut" -> result.success(pinShortcut(call))
            "installedAmong" -> background(result, apkReaders) {
                call.argument<List<String>>("packages").orEmpty()
                    .filter { runCatching { pm.getPackageInfo(it, 0) }.isSuccess }
            }
            "installedFrom" -> background(result, apkReaders) { installedFrom(call.argument<List<String>>("paths").orEmpty()) }
            "apkInfo" -> background(result, apkReaders) { apkInfo(requireNotNull(call.argument<String>("path"))) }
            // Direto no instalador: um VIEW genérico listaria o próprio Nexa ("Abrir com Nexa") no seletor.
            "install" -> start(result, call.argument<String>("path")?.let { path ->
                @Suppress("DEPRECATION")
                Intent(Intent.ACTION_INSTALL_PACKAGE)
                    .setData(FileProvider.getUriForFile(activity, activity.packageName + ".files", File(path)))
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            })
            "openUrl" -> start(result, call.argument<String>("url")?.let { Intent(Intent.ACTION_VIEW, Uri.parse(it)) })
            "launch" -> start(result, pkg?.let { pm.getLaunchIntentForPackage(it) })
            "details" -> start(result, pkg?.let {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$it"))
            })
            "uninstall" -> start(result, pkg?.let { Intent(Intent.ACTION_DELETE, Uri.parse("package:$it")) })
            "setAs" -> runCatching { setAsIntent(requireNotNull(call.argument<String>("path"))) }
                .fold({ start(result, it) }, { result.error("apps_error", it.message, null) })
            "takeRemoved" -> result.success(PackageRemovedReceiver.take(activity))
            "installed" -> background(result) { pkg != null && runCatching { pm.getPackageInfo(pkg, 0) }.isSuccess }
            "storageAccess" -> result.success(storageAccess())
            "usageAccessSettings" -> openUsageAccess(result)
            "storageStats" -> background(result) { storageStats() }
            "lastUsed" -> background(result) { lastUsed() }
            "musicLibrary" -> background(result) { musicLibrary() }
            // "Compartilhar o Nexa": o base.apk instalado, servido pela página Wi-Fi.
            "ownApk" -> result.success(activity.applicationInfo.sourceDir)
            else -> result.notImplemented()
        }
    }

    private fun background(result: MethodChannel.Result, on: ExecutorService = io, work: () -> Any?) {
        on.execute { reply(result, runCatching(work)) }
    }

    private fun reply(result: MethodChannel.Result, outcome: Result<Any?>) {
        main.post {
            outcome.fold(
                onSuccess = { result.success(it) },
                onFailure = { result.error("apps_error", it.message, null) },
            )
        }
    }

    private fun start(result: MethodChannel.Result, intent: Intent?) {
        if (intent == null) {
            result.success(false)
            return
        }
        runCatching { activity.startActivity(intent) }
            .onSuccess { result.success(true) }
            .onFailure { result.error("apps_error", it.message, null) }
    }

    private fun listApps(): List<Map<String, Any?>> =
        pm.getInstalledApplications(0).mapNotNull { app ->
            val info = runCatching { pm.getPackageInfo(app.packageName, 0) }.getOrNull() ?: return@mapNotNull null
            val splits = app.splitSourceDirs.orEmpty().toList()
            mapOf(
                "package" to app.packageName,
                "label" to app.loadLabel(pm).toString(),
                "version" to (info.versionName ?: ""),
                "apk" to app.sourceDir,
                "splits" to splits,
                "size" to (listOf(app.sourceDir) + splits).sumOf { File(it).length() },
                "installed" to info.firstInstallTime,
                "updated" to info.lastUpdateTime,
                "system" to ((app.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                "launchable" to (pm.getLaunchIntentForPackage(app.packageName) != null),
            )
        }

    /** "granted" / "denied" / "unsupported": o espaço por app exige Acesso ao uso (API 26+). */
    private fun storageAccess(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return "unsupported"
        val ops = activity.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), activity.packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), activity.packageName)
        }
        return if (mode == AppOpsManager.MODE_ALLOWED) "granted" else "denied"
    }

    /** Tela "Acesso ao uso" já no Nexa quando o aparelho aceita; senão a lista geral. */
    private fun openUsageAccess(result: MethodChannel.Result) {
        val generic = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
        val direct = Intent(generic).setData(Uri.parse("package:${activity.packageName}"))
        runCatching { activity.startActivity(direct) }
            .recoverCatching { activity.startActivity(generic) }
            .onSuccess { result.success(true) }
            .onFailure { result.error("apps_error", it.message, null) }
    }

    /** App, dados e cache de cada app instalado (como em Configurações > Apps); {"denied": true} sem permissão. */
    /** Músicas que o sistema já indexou, com as tags (o MediaStore lê uma vez; aqui é só consulta). */
    private fun musicLibrary(): List<Map<String, Any?>> {
        val cols = arrayOf(
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.DURATION,
        )
        val out = ArrayList<Map<String, Any?>>()
        activity.contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, cols, "${MediaStore.Audio.Media.IS_MUSIC} != 0", null, null,
        )?.use { c ->
            while (c.moveToNext()) {
                val path = c.getString(0) ?: continue
                out.add(mapOf(
                    "path" to path, "title" to c.getString(1), "artist" to c.getString(2),
                    "album" to c.getString(3), "track" to c.getInt(4), "ms" to c.getLong(5),
                ))
            }
        }
        return out
    }

    /** A última vez que cada app foi aberto e os que trabalham sem ser abertos (teclado, tela inicial, acessibilidade). */
    private fun lastUsed(): Map<String, Any?> {
        if (storageAccess() != "granted") return mapOf("denied" to true)
        val usage = activity.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val last = HashMap<String, Long>()
        usage.queryUsageStats(UsageStatsManager.INTERVAL_YEARLY, now - 2 * 365 * 24 * 60 * 60 * 1000L, now).orEmpty().forEach {
            // Antes de 2010 é "nunca": o Android guarda zero, ou a data de fábrica.
            if (it.lastTimeUsed > 1262304000000L) last.merge(it.packageName, it.lastTimeUsed, ::maxOf)
        }
        val working = HashSet<String>()
        activity.getSystemService(InputMethodManager::class.java)?.enabledInputMethodList?.forEach { working.add(it.packageName) }
        Settings.Secure.getString(activity.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            ?.split(':')?.forEach { working.add(it.substringBefore('/')) }
        activity.getSystemService(DevicePolicyManager::class.java)?.activeAdmins?.forEach { working.add(it.packageName) }
        pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
            .forEach { working.add(it.activityInfo.packageName) }
        return mapOf("last" to last, "working" to working.toList())
    }

    private fun storageStats(): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return mapOf("unsupported" to true)
        val ssm = activity.getSystemService(Context.STORAGE_STATS_SERVICE) as StorageStatsManager
        val user = Process.myUserHandle()
        return try {
            val apps = pm.getInstalledApplications(0).mapNotNull { app ->
                val stats = try {
                    ssm.queryStatsForPackage(StorageManager.UUID_DEFAULT, app.packageName, user)
                } catch (_: PackageManager.NameNotFoundException) {
                    return@mapNotNull null // desinstalado no meio da leitura
                }
                mapOf(
                    "package" to app.packageName,
                    "label" to app.loadLabel(pm).toString(),
                    "system" to ((app.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                    "app" to stats.appBytes,
                    "data" to stats.dataBytes,
                    "cache" to stats.cacheBytes,
                    "externalCache" to
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) stats.externalCacheBytes else null,
                )
            }
            mapOf("apps" to apps)
        } catch (_: SecurityException) {
            mapOf("denied" to true)
        }
    }

    /** Nome, pacote e versão de um .apk, e a versão instalada (se houver). */
    /** Destes .apk, os que são exatamente a versão instalada agora, com a hora em que ela entrou. */
    private fun installedFrom(paths: List<String>): List<Map<String, Any?>> = paths.mapNotNull { path ->
        val apk = pm.getPackageArchiveInfo(path, 0) ?: return@mapNotNull null
        val now = runCatching { pm.getPackageInfo(apk.packageName, 0) }.getOrNull() ?: return@mapNotNull null
        if (PackageInfoCompat.getLongVersionCode(apk) != PackageInfoCompat.getLongVersionCode(now)) return@mapNotNull null
        mapOf(
            "path" to path,
            "label" to (now.applicationInfo?.loadLabel(pm)?.toString() ?: apk.packageName),
            "updated" to now.lastUpdateTime,
        )
    }

    private fun apkInfo(path: String): Map<String, Any?>? {
        val info = pm.getPackageArchiveInfo(path, 0) ?: return null
        val app = info.applicationInfo?.apply {
            sourceDir = path
            publicSourceDir = path
        }
        val installed = runCatching { pm.getPackageInfo(info.packageName, 0).versionName }.getOrNull()
        return mapOf(
            "package" to info.packageName,
            "label" to app?.loadLabel(pm)?.toString(),
            "version" to info.versionName,
            "installed" to installed,
        )
    }

    /** Seletor "Usar como" do sistema (papel de parede, foto do contato) para uma imagem. */
    private fun setAsIntent(path: String): Intent {
        val file = File(path)
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".files", file)
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(file.extension.lowercase()) ?: "image/*"
        val intent = Intent(Intent.ACTION_ATTACH_DATA)
            .setDataAndType(uri, mime)
            .putExtra("mimeType", mime)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return Intent.createChooser(intent, activity.getString(R.string.use_as))
    }

    /** Atalho na tela inicial para uma pasta ou arquivo (o launcher pede confirmação). */
    private fun pinShortcut(call: MethodCall): Boolean {
        val path = call.argument<String>("path") ?: return false
        val label = call.argument<String>("label") ?: File(path).name
        if (!ShortcutManagerCompat.isRequestPinShortcutSupported(activity)) return false
        val intent = Intent(activity, MainActivity::class.java)
            .setAction(IncomingBridge.ACTION_OPEN_PATH)
            .putExtra(IncomingBridge.EXTRA_PATH, path)
            .putExtra(IncomingBridge.EXTRA_TOKEN, shortcutToken(activity))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val info = ShortcutInfoCompat.Builder(activity, "path:" + path.hashCode())
            .setShortLabel(label.take(24))
            .setLongLabel(label)
            .setIcon(IconCompat.createWithResource(activity, R.mipmap.ic_launcher))
            .setIntent(intent)
            .build()
        return ShortcutManagerCompat.requestPinShortcut(activity, info, null)
    }

    private fun iconPng(pkg: String): ByteArray = encode(draw(pm.getApplicationIcon(pkg), 144), png = true)

    private fun draw(drawable: Drawable, size: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(Canvas(bitmap))
        return bitmap
    }

    private fun encode(bitmap: Bitmap, png: Boolean): ByteArray = ByteArrayOutputStream().use { out ->
        bitmap.compress(if (png) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG, if (png) 100 else 82, out)
        out.toByteArray()
    }

    /** Quadro mais próximo (keyframe, rápido) do tempo [ms], com o lado maior em [size] px. */
    // Abre e solta o decodificador a cada quadro: nada fica preso enquanto o player usa o MediaCodec.
    private fun videoLength(path: String): Long? = MediaMetadataRetriever().run {
        try {
            setDataSource(path)
            extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
        } finally {
            release()
        }
    }

    private fun frameAt(path: String, ms: Long, size: Int): ByteArray? = MediaMetadataRetriever().run {
        try {
            setDataSource(path)
            frameOf(this, ms * 1000, size)?.let { encode(it, png = false) }
        } finally {
            release()
        }
    }

    private fun frameOf(r: MediaMetadataRetriever, us: Long, size: Int): Bitmap? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            r.getScaledFrameAtTime(us, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, size, size)
        } else {
            r.getFrameAtTime(us, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)?.let {
                val k = size.toFloat() / maxOf(it.width, it.height)
                Bitmap.createScaledBitmap(it, (it.width * k).toInt().coerceAtLeast(1), (it.height * k).toInt().coerceAtLeast(1), true)
            }
        }

    /** Miniatura de vídeo (quadro), capa embutida da música ou ícone do APK; null se não houver. */
    private fun thumb(path: String, kind: String, size: Int): ByteArray? = runCatching {
        when (kind) {
            "video" -> {
                val bmp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    ThumbnailUtils.createVideoThumbnail(File(path), Size(size, size), null)
                } else {
                    @Suppress("DEPRECATION")
                    ThumbnailUtils.createVideoThumbnail(path, MediaStore.Images.Thumbnails.MINI_KIND)
                }
                bmp?.let { encode(it, png = false) }
            }
            "photo" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                encode(ThumbnailUtils.createImageThumbnail(File(path), Size(size, size), null), png = false)
            } else {
                null
            }
            "audio" -> MediaMetadataRetriever().run {
                try {
                    setDataSource(path)
                    embeddedPicture?.let { art ->
                        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                        BitmapFactory.decodeByteArray(art, 0, art.size, bounds)
                        var sample = 1
                        while (bounds.outWidth / (sample * 2) >= size) sample *= 2
                        BitmapFactory.decodeByteArray(art, 0, art.size, BitmapFactory.Options().apply { inSampleSize = sample })
                            ?.let { encode(it, png = false) }
                    }
                } finally {
                    release()
                }
            }
            "apk" -> pm.getPackageArchiveInfo(path, 0)?.applicationInfo?.let { app ->
                // Sem isto o PackageManager não acha os recursos de um APK não instalado.
                app.sourceDir = path
                app.publicSourceDir = path
                encode(draw(app.loadIcon(pm), size), png = true)
            }
            else -> null
        }
    }.getOrNull()
}

const val THUMB_DROPPED = "thumb_dropped"

/**
 * Fila de miniaturas: 2 threads em prioridade de fundo, a mais NOVA primeiro (o que está na tela ao
 * rolar) e no máximo [CAPACITY] pendentes; as mais velhas (já fora da tela) são descartadas e
 * avisadas por [onDrop], para o Dart pedir de novo se o item voltar a aparecer.
 */
class ThumbQueue {
    private class Task(val work: () -> Unit, val onDrop: () -> Unit) : Runnable {
        override fun run() {
            Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND)
            work()
        }
    }

    private val deque = LinkedBlockingDeque<Runnable>()
    private val pool = ThreadPoolExecutor(2, 2, 30, TimeUnit.SECONDS, deque).apply { allowCoreThreadTimeOut(true) }

    fun submit(work: () -> Unit, onDrop: () -> Unit) {
        val dropped = mutableListOf<Task>()
        synchronized(deque) {
            // Com threads livres o executor entrega direto; senão entra no topo da pilha.
            if (pool.activeCount < pool.maximumPoolSize && deque.isEmpty()) {
                pool.execute(Task(work, onDrop))
                return
            }
            deque.offerFirst(Task(work, onDrop))
            while (deque.size > CAPACITY) (deque.pollLast() as? Task)?.let(dropped::add)
        }
        dropped.forEach { it.onDrop() }
    }

    companion object {
        const val CAPACITY = 24
    }
}
