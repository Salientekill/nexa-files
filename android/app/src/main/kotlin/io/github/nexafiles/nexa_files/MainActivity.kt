package io.github.nexafiles.nexa_files

import android.content.BroadcastReceiver
import android.content.Context
import android.app.PictureInPictureParams
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.media.AudioManager
import android.media.MediaScannerConnection
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.storage.StorageManager
import android.provider.Settings
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

// FragmentActivity: exigido pelo local_auth (BiometricPrompt) para destrancar o cofre com digital.
class MainActivity : FlutterFragmentActivity() {
    private var incoming: IncomingBridge? = null
    private var pipChannel: MethodChannel? = null
    // Proporção do vídeo tocando; não nulo = entra em janela flutuante ao apertar Home.
    private var autoPip: Rational? = null
    private var multicast: WifiManager.MulticastLock? = null
    private var audioChannel: MethodChannel? = null
    private var notify: NotifyBridge? = null
    // statfs e StorageManager passam pelo FUSE/binder: lentos com o Media Provider ocupado, fora da principal.
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val watchdog by lazy { MainThreadWatchdog(this) }
    private val saf = SafBridge(this)
    private val stickers = StickerBridge(this)
    private val speech = SpeechBridge()
    private var media: MediaBridge? = null

    // Fone desconectado: avisa o Dart, que pausa os players (opção "Pausar ao desconectar o fone").
    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) audioChannel?.invokeMethod("noisy", null)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!watchdog.isAlive) watchdog.start()
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        // Broadcast protegido do sistema: chega mesmo com NOT_EXPORTED, que o Android 13+ exige declarar.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(noisyReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(noisyReceiver, filter)
        }
    }

    override fun onDestroy() {
        unregisterReceiver(noisyReceiver)
        notify?.dispose()
        saf.dispose()
        stickers.dispose()
        speech.dispose()
        media?.dispose()
        watchdog.interrupt()
        io.shutdown()
        super.onDestroy()
    }

    /**
     * "Voltar" no Início só tira o app da frente, como o botão Início. Encerrar a Activity acabaria com o motor Dart e
     * com o que estivesse andando: exclusão, cópia, download, música.
     */
    override fun finish() {
        if (!isTaskRoot || !moveTaskToBack(true)) super.finish()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        autoPip?.let { enterPip(it) }
    }

    override fun onPictureInPictureModeChanged(inPip: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(inPip, newConfig)
        pipChannel?.invokeMethod("pipChanged", inPip)
    }

    private fun enterPip(ratio: Rational): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        // O Android só aceita proporções entre 1:2,39 e 2,39:1.
        val r = ratio.toFloat().coerceIn(1 / 2.39f, 2.39f)
        val safe = Rational((r * 1000).toInt(), 1000)
        return enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(safe).build())
    }

    private fun ratioOf(call: io.flutter.plugin.common.MethodCall): Rational =
        Rational(call.argument<Int>("w")?.coerceAtLeast(1) ?: 16, call.argument<Int>("h")?.coerceAtLeast(1) ?: 9)

    /** Brilho da janela (0..1); -1 = segue o brilho do sistema. */
    private fun brightness(): Double {
        val own = window.attributes.screenBrightness
        if (own >= 0) return own.toDouble()
        return Settings.System.getInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS, 128) / 255.0
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        incoming?.handle(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        incoming = IncomingBridge(this, MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/intent"))
            .also { it.handle(intent) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/apps").setMethodCallHandler(AppsBridge(this))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/saf").setMethodCallHandler(saf)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/stickers").setMethodCallHandler(stickers)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/speech").setMethodCallHandler(speech)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/photos").setMethodCallHandler(PhotoBridge(this))
        val recorderChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/recorder")
        recorderChannel.setMethodCallHandler(RecorderService.Bridge(this, recorderChannel))
        val mediaChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/media")
        media?.dispose()
        media = MediaBridge(this, mediaChannel).also { mediaChannel.setMethodCallHandler(it) }
        flutterEngine.platformViewsController.registry
            .registerViewFactory("nexa/scan_camera", ScanCameraFactory(this, flutterEngine.dartExecutor.binaryMessenger))
        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/pip")
        audioChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/audio")
        val notifyChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/notify")
        notify?.dispose()
        notify = NotifyBridge(this, notifyChannel).also { notifyChannel.setMethodCallHandler(it) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexa/platform").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "stat" -> {
                        val path = requireNotNull(call.argument<String>("path")) { "path ausente" }
                        background(result) { StatFs(path).let { listOf(it.totalBytes, it.availableBytes) } }
                    }
                    "volumes" -> background(result) { volumes() }
                    "scanMedia" -> {
                        // Mantém a galeria e outros apps em dia após copiar/mover/excluir.
                        val paths = call.argument<List<String>>("paths").orEmpty().toTypedArray()
                        MediaScannerConnection.scanFile(this, paths, null, null)
                        result.success(null)
                    }
                    // As cores passam de 31 bits: o canal as entrega como Long.
                    "widgetStyle" -> background(result) {
                        StorageWidget.style(
                            applicationContext,
                            call.argument<String>("mode") ?: "system",
                            requireNotNull(call.argument<Number>("light")).toInt(),
                            requireNotNull(call.argument<Number>("dark")).toInt(),
                        )
                        null
                    }
                    "widgetRefresh" -> background(result) {
                        StorageWidget.refresh(applicationContext)
                        null
                    }
                    "widgetCanPin" -> result.success(StorageWidget.canPin(this))
                    "widgetPin" -> result.success(StorageWidget.pin(this))
                    "tiles" -> result.success(mapOf("canAsk" to QuickTiles.canAsk(), "added" to QuickTiles.added(this)))
                    "tileAsk" -> QuickTiles.ask(this, call.argument<String>("tile").orEmpty()) { result.success(it) }
                    "brightness" -> result.success(brightness())
                    "setBrightness" -> {
                        val v = call.argument<Double>("value") ?: -1.0
                        window.attributes = window.attributes.apply { screenBrightness = v.toFloat() }
                        result.success(null)
                    }
                    "volume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        result.success(listOf(am.getStreamVolume(AudioManager.STREAM_MUSIC), am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)))
                    }
                    "setVolume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, call.argument<Int>("value") ?: 0, 0)
                        result.success(null)
                    }
                    "keepScreenOn" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "secureScreen" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    "pip" -> result.success(enterPip(ratioOf(call)))
                    "autoPip" -> {
                        autoPip = if (call.argument<Boolean>("on") == true) ratioOf(call) else null
                        result.success(null)
                    }
                    "spaceNotice" -> { SpaceNotice.enable(this, call.argument<Boolean>("on") == true); result.success(null) }
                    "spaceFound" -> {
                        SpaceNotice.found(
                            this, requireNotNull(call.argument<Number>("bytes")).toLong(), call.argument<String>("what").orEmpty(),
                        )
                        result.success(null)
                    }
                    "photoReader" -> { PhotoReader.enable(this, call.argument<Boolean>("on") == true); result.success(null) }
                    "photoReaderNow" -> { PhotoReader.now(this); result.success(null) }
                    "photoReaderStop" -> { PhotoReader.stop(this); result.success(null) }
                    "photoReaderRunning" -> result.success(PhotoReader.running)
                    "metered" -> result.success(
                        (getSystemService(Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager).isActiveNetworkMetered,
                    )
                    "multicastLock" -> {
                        // Sem a trava, muitos aparelhos descartam broadcasts do Wi-Fi para poupar bateria.
                        if (call.argument<Boolean>("on") == true) {
                            if (multicast == null) {
                                val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                                multicast = wifi.createMulticastLock("nexa-nearby").apply {
                                    setReferenceCounted(false)
                                    acquire()
                                }
                            }
                        } else {
                            multicast?.release()
                            multicast = null
                        }
                        result.success(null)
                    }
                    "deviceName" -> result.success(
                        Settings.Global.getString(contentResolver, "device_name")
                            ?: "${Build.MANUFACTURER} ${Build.MODEL}",
                    )
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("platform_error", e.message, null)
            }
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            val outcome = runCatching(work)
            main.post {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error("platform_error", it.message, null) },
                )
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
