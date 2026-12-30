package io.github.nexafiles.nexa_files

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Gravador de voz: segue com a tela apagada ou com o app fechado, e a notificação pausa e termina.
 *
 * Grava em AAC solto (ADTS), que continua inteiro se o aparelho desligar no meio, e só no fim passa para .m4a. O que
 * sobrou de uma gravação interrompida é recuperado na próxima vez que o gravador abre.
 */
class RecorderService : Service() {
    private var wake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            PAUSE -> toggle(this)
            STOP -> finish(this, null)
            else -> begin()
        }
        if (self == null) stopSelf() // botão de uma notificação antiga
        return START_NOT_STICKY
    }

    private fun begin() {
        self = this
        try {
            val n = notice(this)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            } else {
                startForeground(ID, n)
            }
            wake = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "nexa:gravador").apply { acquire(MAX_MS) }
            if (recorder == null && !saving) leave() // terminou antes de o serviço nascer
        } catch (e: Exception) {
            // O Android não deixou ficar em segundo plano: a gravação segue enquanto o app estiver aberto.
            stopSelf()
        }
    }

    private fun leave() {
        wake?.let { if (it.isHeld) it.release() }
        wake = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        wake?.let { if (it.isHeld) it.release() }
        if (self === this) self = null
        super.onDestroy()
    }

    class Bridge(context: Context, private val channel: MethodChannel) : MethodChannel.MethodCallHandler {
        private val app = context.applicationContext

        init {
            tell = { runCatching { channel.invokeMethod("changed", state()) } }
        }

        override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
            try {
                when (call.method) {
                    "state" -> result.success(state())
                    "start" -> {
                        language = call.argument<String>("language") ?: language
                        start(app, requireNotNull(call.argument<String>("path")))
                        result.success(state())
                    }
                    "pause" -> { toggle(app); result.success(state()) }
                    "stop" -> finish(app) { it.fold({ p -> result.success(p) }, { e -> result.error("recorder", e.message, null) }) }
                    "recover" -> recover(app) { result.success(it) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("recorder", e.message, null)
            }
        }
    }

    companion object {
        private const val ID = 7305
        private const val CHANNEL = "recorder"
        private const val PAUSE = "nexa.recorder.PAUSE"
        private const val STOP = "nexa.recorder.STOP"
        private const val MAX_MS = 12 * 60 * 60 * 1000L

        private val main = Handler(Looper.getMainLooper())
        private val io = Executors.newSingleThreadExecutor()
        private var self: RecorderService? = null
        private var tell: (() -> Unit)? = null

        private var recorder: MediaRecorder? = null
        private var raw: File? = null
        private var target = ""
        private var language = "pt" // o do app, que pode não ser o do aparelho
        private var paused = false
        private var before = 0L // tempo gravado até a última pausa
        private var since = 0L
        private var saving = false

        private fun elapsed() = before + if (recorder != null && !paused) SystemClock.elapsedRealtime() - since else 0

        private fun state(): Map<String, Any?> = mapOf(
            "on" to (recorder != null),
            "paused" to paused,
            "saving" to saving,
            "ms" to elapsed(),
            "path" to target,
            "level" to if (paused) 0 else runCatching { recorder?.maxAmplitude }.getOrNull() ?: 0,
        )

        private fun dir(context: Context) = File(context.filesDir, "gravando").apply { mkdirs() }

        @SuppressLint("MissingPermission") // a tela pede o microfone antes
        private fun start(context: Context, path: String) {
            check(recorder == null && !saving) { "busy" }
            val file = File(dir(context), "${System.currentTimeMillis()}.aac")
            File(file.path + ".txt").writeText(path) // para onde vai, se for preciso recuperar
            @Suppress("DEPRECATION")
            val r = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) MediaRecorder(context) else MediaRecorder()
            try {
                r.setAudioSource(MediaRecorder.AudioSource.MIC)
                r.setOutputFormat(MediaRecorder.OutputFormat.AAC_ADTS)
                r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                r.setAudioChannels(1)
                r.setAudioSamplingRate(44100)
                r.setAudioEncodingBitRate(96_000)
                r.setOutputFile(file.path)
                // Outro app tomou o microfone ou acabou o espaço: guarda o que já tem.
                r.setOnErrorListener { _, _, _ -> finish(context, null) }
                r.prepare()
                r.start()
            } catch (e: Exception) {
                r.release()
                discard(file)
                throw e
            }
            recorder = r
            raw = file
            target = path
            paused = false
            before = 0
            since = SystemClock.elapsedRealtime()
            runCatching { ContextCompat.startForegroundService(context, Intent(context, RecorderService::class.java)) }
            tell?.invoke()
        }

        private fun toggle(context: Context) {
            val r = recorder ?: return
            if (paused) {
                r.resume()
                since = SystemClock.elapsedRealtime()
            } else {
                r.pause()
                before = elapsed()
            }
            paused = !paused
            if (self != null) context.getSystemService(NotificationManager::class.java).notify(ID, notice(context))
            tell?.invoke()
        }

        /** Termina e guarda. [done] recebe o caminho final, na thread principal. */
        private fun finish(context: Context, done: ((Result<String>) -> Unit)?) {
            val r = recorder
            val file = raw
            if (r == null || file == null) {
                self?.leave()
                done?.invoke(Result.failure(IllegalStateException("stopped")))
                return
            }
            before = elapsed()
            recorder = null
            raw = null
            paused = false
            saving = true
            val stopped = runCatching { r.stop() } // falha quando não chegou som nenhum
            r.release()
            tell?.invoke()
            io.execute {
                val out = runCatching {
                    if (file.length() == 0L) stopped.getOrThrow()
                    pack(context, file, File(target))
                }
                main.post {
                    saving = false
                    self?.leave()
                    done?.invoke(out)
                    tell?.invoke()
                }
            }
        }

        /** O que ficou de uma gravação cortada (bateria, app fechado à força) vira arquivo agora. */
        private fun recover(context: Context, done: (List<String>) -> Unit) {
            val busy = raw?.path
            if (saving) return done(emptyList())
            io.execute {
                val saved = dir(context).listFiles { f -> f.name.endsWith(".aac") && f.path != busy }.orEmpty().mapNotNull { f ->
                    val note = File(f.path + ".txt")
                    val to = if (note.exists()) note.readText() else null
                    if (to == null || f.length() < 1024) {
                        discard(f)
                        null
                    } else {
                        runCatching { pack(context, f, File(to)) }.getOrNull()
                    }
                }
                main.post { done(saved) }
            }
        }

        private fun discard(f: File) {
            f.delete()
            File(f.path + ".txt").delete()
        }

        /** Passa o AAC para .m4a, sem recodificar, e só então apaga o original. */
        private fun pack(context: Context, from: File, wanted: File): String {
            wanted.parentFile?.mkdirs()
            var out = wanted
            var n = 1
            while (out.exists()) out = File(wanted.parentFile, "${wanted.nameWithoutExtension} (${n++}).${wanted.extension}")
            val part = File(out.path + ".nexa-tmp")
            val extractor = MediaExtractor()
            var muxer: MediaMuxer? = null
            try {
                extractor.setDataSource(from.path)
                check(extractor.trackCount > 0) { "sem som" }
                extractor.selectTrack(0)
                muxer = MediaMuxer(part.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                val track = muxer.addTrack(extractor.getTrackFormat(0))
                muxer.start()
                val buffer = ByteBuffer.allocate(1 shl 16)
                val info = MediaCodec.BufferInfo()
                while (true) {
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) break
                    info.set(0, size, extractor.sampleTime, MediaCodec.BUFFER_FLAG_KEY_FRAME)
                    muxer.writeSampleData(track, buffer, info)
                    extractor.advance()
                }
                muxer.stop()
            } catch (e: Exception) {
                part.delete()
                throw e
            } finally {
                runCatching { muxer?.release() }
                extractor.release()
            }
            check(part.renameTo(out)) { "rename" }
            discard(from)
            MediaScannerConnection.scanFile(context, arrayOf(out.path), null, null)
            return out.path
        }

        private fun notice(context: Context): Notification {
            val words = context.createConfigurationContext(
                Configuration(context.resources.configuration).apply { setLocale(Locale.forLanguageTag(language)) },
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(CHANNEL, words.getString(R.string.recorder_channel), NotificationManager.IMPORTANCE_LOW),
                )
            }
            fun send(action: String, code: Int) = PendingIntent.getService(
                context, code, Intent(context, RecorderService::class.java).setAction(action),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val open = PendingIntent.getActivity(
                context, ID,
                Intent(context, MainActivity::class.java).setAction(IncomingBridge.ACTION_SHORTCUT)
                    .putExtra(IncomingBridge.EXTRA_TARGET, "recorder").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val b = NotificationCompat.Builder(context, CHANNEL).setSmallIcon(R.drawable.ic_stat_nexa)
                .setContentTitle(words.getString(if (paused) R.string.recorder_paused else R.string.recorder_on))
                .setColor(0xFFF43F5E.toInt()).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(open)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .addAction(0, words.getString(if (paused) R.string.recorder_resume else R.string.recorder_pause), send(PAUSE, 1))
                .addAction(0, words.getString(R.string.recorder_stop), send(STOP, 2))
            if (paused) {
                b.setShowWhen(false)
            } else {
                b.setWhen(System.currentTimeMillis() - elapsed()).setUsesChronometer(true).setShowWhen(true)
            }
            return b.build()
        }
    }
}
