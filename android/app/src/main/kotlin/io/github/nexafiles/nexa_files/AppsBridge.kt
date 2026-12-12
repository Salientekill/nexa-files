package io.github.nexafiles.nexa_files

import android.app.Activity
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
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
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
            "launch" -> start(result, pkg?.let { pm.getLaunchIntentForPackage(it) })
            "details" -> start(result, pkg?.let {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$it"))
            })
            "uninstall" -> start(result, pkg?.let { Intent(Intent.ACTION_DELETE, Uri.parse("package:$it")) })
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
