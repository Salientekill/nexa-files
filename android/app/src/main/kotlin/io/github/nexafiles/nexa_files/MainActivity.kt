package io.github.nexafiles.nexa_files

import android.content.Context
import android.content.Intent
import android.media.MediaScannerConnection
import android.os.Build
import android.os.StatFs
import android.os.storage.StorageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var incoming: IncomingBridge? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        incoming?.handle(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        incoming = IncomingBridge(this, MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/intent"))
            .also { it.handle(intent) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/apps").setMethodCallHandler(AppsBridge(this))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/platform").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "stat" -> {
                        val path = requireNotNull(call.argument<String>("path")) { "path ausente" }
                        val stat = StatFs(path)
                        result.success(listOf(stat.totalBytes, stat.availableBytes))
                    }
                    "volumes" -> result.success(volumes())
                    "scanMedia" -> {
                        // Mantém a galeria e outros apps em dia após copiar/mover/excluir.
                        val paths = call.argument<List<String>>("paths").orEmpty().toTypedArray()
                        MediaScannerConnection.scanFile(this, paths, null, null)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("platform_error", e.message, null)
            }
        }
    }

    private fun volumes(): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        val sm = getSystemService(Context.STORAGE_SERVICE) as StorageManager
        return sm.storageVolumes.mapNotNull { v ->
            val dir = v.directory ?: return@mapNotNull null
            mapOf(
                "path" to dir.absolutePath,
                "label" to v.getDescription(this),
                "removable" to v.isRemovable,
                "primary" to v.isPrimary,
            )
        }
    }
}
