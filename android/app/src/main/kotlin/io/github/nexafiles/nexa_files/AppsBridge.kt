package io.github.nexafiles.nexa_files

import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.StorageStatsManager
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
import android.webkit.MimeTypeMap
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.storage.StorageManager
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/** Gerenciador de apps: lista, ícones e ações que só o Android sabe fazer. */
class AppsBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val io = Executors.newSingleThreadExecutor()
    // Miniaturas de vídeo/música/APK: pool próprio para não esperar atrás da lista de apps.
    private val thumbs = Executors.newFixedThreadPool(2)
    private val main = Handler(Looper.getMainLooper())
    private val pm: PackageManager get() = activity.packageManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("package")
        when (call.method) {
            // Listar e desenhar ícones é lento com centenas de apps: fora da thread principal.
            "list" -> background(result) { listApps() }
            "icon" -> background(result) { pkg?.let(::iconPng) }
            "thumb" -> background(result, thumbs) {
                thumb(requireNotNull(call.argument<String>("path")), call.argument<String>("kind") ?: "", call.argument<Int>("size") ?: 192)
            }
            "pinShortcut" -> result.success(pinShortcut(call))
            "apkInfo" -> background(result, thumbs) { apkInfo(requireNotNull(call.argument<String>("path"))) }
            "openUrl" -> start(result, call.argument<String>("url")?.let { Intent(Intent.ACTION_VIEW, Uri.parse(it)) })
            "launch" -> start(result, pkg?.let { pm.getLaunchIntentForPackage(it) })
            "details" -> start(result, pkg?.let {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$it"))
            })
            "uninstall" -> start(result, pkg?.let { Intent(Intent.ACTION_DELETE, Uri.parse("package:$it")) })
            "setAs" -> runCatching { setAsIntent(requireNotNull(call.argument<String>("path"))) }
                .fold({ start(result, it) }, { result.error("apps_error", it.message, null) })
            "installed" -> result.success(pkg != null && runCatching { pm.getPackageInfo(pkg, 0) }.isSuccess)
            "storageAccess" -> result.success(storageAccess())
            "usageAccessSettings" -> openUsageAccess(result)
            "storageStats" -> background(result) { storageStats() }
            else -> result.notImplemented()
        }
    }

    private fun background(
        result: MethodChannel.Result,
        pool: java.util.concurrent.Executor = io,
        work: () -> Any?,
    ) {
        pool.execute {
            val outcome = runCatching(work)
            main.post {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error("apps_error", it.message, null) },
                )
            }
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
        return Intent.createChooser(intent, "Usar como")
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
