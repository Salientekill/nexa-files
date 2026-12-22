package io.github.nexafiles.nexa_files

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.graphics.BitmapFactory
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import java.util.UUID
import io.flutter.plugin.common.MethodChannel
import androidx.media.app.NotificationCompat as MediaNotificationCompat

/**
 * Notificações (progresso de tarefas, servidor ligado), MediaSession do player e "Definir como toque".
 * Canal "nexa/notify". Os botões das notificações voltam ao Dart por "action" e "media".
 */
class NotifyBridge(private val activity: Activity, private val channel: MethodChannel) :
    MethodChannel.MethodCallHandler {
    private val nm = NotificationManagerCompat.from(activity)
    private val main = Handler(Looper.getMainLooper())
    private val shown = mutableSetOf<Int>()
    private var session: MediaSessionCompat? = null
    // Segredo por processo nos PendingIntents (imutáveis): um broadcast forjado não o conhece.
    private val token = UUID.randomUUID().toString()

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.getStringExtra(EXTRA_TOKEN) != token) return
            val id = intent.getIntExtra(EXTRA_ID, 0)
            when (intent.action) {
                ACTION_TASK -> channel.invokeMethod("action", mapOf("id" to id, "action" to intent.getStringExtra(EXTRA_KEY)))
                ACTION_MEDIA -> channel.invokeMethod("media", mapOf("cmd" to intent.getStringExtra(EXTRA_KEY)))
            }
        }
    }

    init {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val sys = activity.getSystemService(NotificationManager::class.java)
            sys.createNotificationChannel(NotificationChannel(CH_TASKS, activity.getString(R.string.channel_tasks), NotificationManager.IMPORTANCE_LOW))
            sys.createNotificationChannel(NotificationChannel(CH_SERVERS, activity.getString(R.string.channel_servers), NotificationManager.IMPORTANCE_LOW))
            sys.createNotificationChannel(NotificationChannel(CH_MEDIA, activity.getString(R.string.channel_media), NotificationManager.IMPORTANCE_LOW))
        }
        val filter = IntentFilter().apply {
            addAction(ACTION_TASK)
            addAction(ACTION_MEDIA)
        }
        // Só os PendingIntents do próprio app chegam aqui: abaixo do Android 13 o ContextCompat
        // protege o receiver com uma permissão de assinatura (senão outro app forjaria Parar/Cancelar).
        ContextCompat.registerReceiver(activity, receiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
    }

    /** O motor Dart morre com a Activity: nenhuma notificação pode ficar com botões mortos. */
    fun dispose() {
        activity.unregisterReceiver(receiver)
        TaskService.releaseAll()
        shown.forEach { nm.cancel(it) }
        PlaybackService.stop(activity)
        nm.cancel(MEDIA_ID)
        session?.release()
        session = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "enabled" -> result.success(nm.areNotificationsEnabled())
                "show" -> {
                    show(call)
                    result.success(null)
                }
                "cancel" -> {
                    val id = call.argument<Int>("id") ?: 0
                    TaskService.release(id, keep = false)
                    nm.cancel(id)
                    shown.remove(id)
                    result.success(null)
                }
                "media" -> {
                    media(call)
                    result.success(null)
                }
                "mediaStop" -> {
                    PlaybackService.stop(activity)
                    nm.cancel(MEDIA_ID)
                    session?.release()
                    session = null
                    result.success(null)
                }
                "canWriteSettings" -> result.success(canWriteSettings())
                "openWriteSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        activity.startActivity(
                            Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS, Uri.parse("package:${activity.packageName}")),
                        )
                    }
                    result.success(null)
                }
                "setRingtone" -> setRingtone(call, result)
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("notify_error", e.message, null)
        }
    }

    private fun pending(action: String, id: Int, key: String): PendingIntent {
        val intent = Intent(action).setPackage(activity.packageName).putExtra(EXTRA_ID, id).putExtra(EXTRA_KEY, key)
            .putExtra(EXTRA_TOKEN, token)
        // requestCode único por botão: senão o Android reaproveita o mesmo PendingIntent com outros extras.
        return PendingIntent.getBroadcast(
            activity, (id * 31 + key.hashCode()), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun openApp(): PendingIntent? = activity.packageManager.getLaunchIntentForPackage(activity.packageName)?.let {
        PendingIntent.getActivity(activity, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    @Suppress("MissingPermission") // areNotificationsEnabled() cobre o POST_NOTIFICATIONS negado
    private fun show(call: MethodCall) {
        val id = requireNotNull(call.argument<Int>("id")) { "id ausente" }
        val progress = call.argument<Double>("progress") // null = sem barra; < 0 = indeterminada
        val ongoing = call.argument<Boolean>("ongoing") == true
        val b = NotificationCompat.Builder(activity, if (call.argument<Boolean>("server") == true) CH_SERVERS else CH_TASKS)
            .setSmallIcon(R.drawable.ic_stat_nexa)
            .setContentTitle(call.argument<String>("title"))
            .setContentText(call.argument<String>("text"))
            .setOngoing(ongoing)
            .setOnlyAlertOnce(true)
            .setAutoCancel(!ongoing)
            .setContentIntent(openApp())
        if (progress != null) b.setProgress(1000, (progress.coerceIn(0.0, 1.0) * 1000).toInt(), progress < 0)
        // Cada botão volta ao Dart pela posição.
        call.argument<List<String>>("actions")?.forEachIndexed { i, label -> b.addAction(0, label, pending(ACTION_TASK, id, "$i")) }
        val n = b.build()
        // O serviço vale mesmo com as notificações desligadas: o Android só não as mostra.
        if (ongoing) TaskService.hold(activity, id, n, idle = call.argument<Boolean>("idle") == true) else TaskService.release(id, keep = true)
        if (!nm.areNotificationsEnabled()) return
        nm.notify(id, n)
        shown.add(id)
    }

    private fun ensureSession(): MediaSessionCompat = session ?: MediaSessionCompat(activity, "nexa").also { s ->
        s.setCallback(object : MediaSessionCompat.Callback() {
            override fun onPlay() = send("play")
            override fun onPause() = send("pause")
            override fun onSkipToNext() = send("next")
            override fun onSkipToPrevious() = send("previous")
            override fun onStop() = send("stop")
            override fun onSeekTo(pos: Long) {
                channel.invokeMethod("media", mapOf("cmd" to "seek", "position" to pos))
            }
        })
        s.isActive = true
        session = s
    }

    private fun send(cmd: String) {
        channel.invokeMethod("media", mapOf("cmd" to cmd))
    }

    /** Atualiza a sessão (tela de bloqueio, fone, Bluetooth) e a notificação de mídia. */
    @Suppress("MissingPermission") // notificações de mídia são isentas do POST_NOTIFICATIONS
    private fun media(call: MethodCall) {
        val s = ensureSession()
        val playing = call.argument<Boolean>("playing") == true
        val title = call.argument<String>("title") ?: ""
        val artist = call.argument<String>("artist") ?: ""
        val duration = (call.argument<Number>("duration") ?: 0).toLong()
        val position = (call.argument<Number>("position") ?: 0).toLong()
        val speed = (call.argument<Number>("speed") ?: 1).toFloat()
        val art = call.argument<ByteArray>("art")?.let { runCatching { BitmapFactory.decodeByteArray(it, 0, it.size) }.getOrNull() }
        s.setMetadata(
            MediaMetadataCompat.Builder()
                .putString(MediaMetadataCompat.METADATA_KEY_TITLE, title)
                .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, artist)
                .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, duration)
                .apply { if (art != null) putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, art) }
                .build(),
        )
        s.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(
                    PlaybackStateCompat.ACTION_PLAY or PlaybackStateCompat.ACTION_PAUSE or
                        PlaybackStateCompat.ACTION_PLAY_PAUSE or PlaybackStateCompat.ACTION_SKIP_TO_NEXT or
                        PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS or PlaybackStateCompat.ACTION_SEEK_TO or
                        PlaybackStateCompat.ACTION_STOP,
                )
                .setState(
                    if (playing) PlaybackStateCompat.STATE_PLAYING else PlaybackStateCompat.STATE_PAUSED,
                    position, if (playing) speed else 0f,
                )
                .build(),
        )
        val n = NotificationCompat.Builder(activity, CH_MEDIA)
            .setSmallIcon(R.drawable.ic_stat_nexa)
            .setContentTitle(title)
            .setContentText(artist)
            .setLargeIcon(art)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(playing)
            .setOnlyAlertOnce(true)
            .setContentIntent(openApp())
            .setDeleteIntent(pending(ACTION_MEDIA, MEDIA_ID, "stop"))
            .addAction(android.R.drawable.ic_media_previous, activity.getString(R.string.media_previous), pending(ACTION_MEDIA, MEDIA_ID, "previous"))
            .addAction(
                if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                activity.getString(if (playing) R.string.media_pause else R.string.media_play),
                pending(ACTION_MEDIA, MEDIA_ID, if (playing) "pause" else "play"),
            )
            .addAction(android.R.drawable.ic_media_next, activity.getString(R.string.media_next), pending(ACTION_MEDIA, MEDIA_ID, "next"))
            .setStyle(MediaNotificationCompat.MediaStyle().setMediaSession(s.sessionToken).setShowActionsInCompactView(0, 1, 2))
            .build()
        if (playing) {
            // Sem o serviço o Android fecha o app com a tela desligada; se não deixar iniciar, fica só a notificação.
            if (!PlaybackService.playing(activity, MEDIA_ID, n)) nm.notify(MEDIA_ID, n)
        } else {
            PlaybackService.paused(activity, n)
            nm.notify(MEDIA_ID, n)
        }
    }

    private fun canWriteSettings() = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.System.canWrite(activity)

    /** Retorna "ok", "permission" (falta WRITE_SETTINGS) ou erro. O arquivo entra no MediaStore antes. */
    private fun setRingtone(call: MethodCall, result: MethodChannel.Result) {
        if (!canWriteSettings()) return result.success("permission")
        val path = requireNotNull(call.argument<String>("path")) { "path ausente" }
        val type = when (call.argument<String>("type")) {
            "notification" -> RingtoneManager.TYPE_NOTIFICATION
            "alarm" -> RingtoneManager.TYPE_ALARM
            else -> RingtoneManager.TYPE_RINGTONE
        }
        MediaScannerConnection.scanFile(activity, arrayOf(path), null) { _, uri ->
            val outcome = runCatching {
                requireNotNull(uri) { "o Android não indexou o arquivo" }
                RingtoneManager.setActualDefaultRingtoneUri(activity, type, uri)
            }
            main.post {
                outcome.fold(
                    onSuccess = { result.success("ok") },
                    onFailure = { result.error("ringtone_error", it.message, null) },
                )
            }
        }
    }

    companion object {
        private const val CH_TASKS = "tasks"
        private const val CH_SERVERS = "servers"
        private const val CH_MEDIA = "media"
        private const val MEDIA_ID = 7001
        private const val ACTION_TASK = "io.github.nexafiles.NOTIFY_ACTION"
        private const val ACTION_MEDIA = "io.github.nexafiles.MEDIA_ACTION"
        private const val EXTRA_ID = "id"
        private const val EXTRA_KEY = "key"
        private const val EXTRA_TOKEN = "token"
    }
}
