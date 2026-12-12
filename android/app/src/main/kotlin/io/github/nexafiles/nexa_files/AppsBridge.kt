package io.github.nexafiles.nexa_files

import android.app.Activity
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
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
    private val main = Handler(Looper.getMainLooper())
    private val pm: PackageManager get() = activity.packageManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("package")
        when (call.method) {
            // Listar e desenhar ícones é lento com centenas de apps: fora da thread principal.
            "list" -> background(result) { listApps() }
            "icon" -> background(result) { pkg?.let(::iconPng) }
            "launch" -> start(result, pkg?.let { pm.getLaunchIntentForPackage(it) })
            "details" -> start(result, pkg?.let {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$it"))
            })
            "uninstall" -> start(result, pkg?.let { Intent(Intent.ACTION_DELETE, Uri.parse("package:$it")) })
            else -> result.notImplemented()
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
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

    private fun iconPng(pkg: String): ByteArray {
        val drawable = pm.getApplicationIcon(pkg)
        val size = 144
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(Canvas(bitmap))
        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        }
    }
}
