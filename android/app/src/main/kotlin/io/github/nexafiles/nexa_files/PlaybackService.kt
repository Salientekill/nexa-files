package io.github.nexafiles.nexa_files

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.content.ContextCompat

/**
 * Serviço em primeiro plano enquanto a música toca: com a tela desligada o Android não fecha o app.
 * Só segura a notificação de mídia (montada no NotifyBridge); o som continua no motor Dart.
 */
class PlaybackService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = notification
        if (intent?.action == ACTION_PAUSE || n == null) {
            // Pausado: solta o primeiro plano mas deixa a notificação (para dar play de novo).
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_DETACH)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(false)
            }
            stopSelf()
            return START_NOT_STICKY
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(id, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(id, n)
        }
        return START_NOT_STICKY
    }

    companion object {
        private const val ACTION_PAUSE = "pause"
        private var notification: Notification? = null
        private var id = 0

        /** Tocando: põe [n] em primeiro plano. Falso se o sistema não deixou (app em segundo plano). */
        fun playing(context: Context, notifId: Int, n: Notification): Boolean {
            notification = n
            id = notifId
            return runCatching {
                ContextCompat.startForegroundService(context, Intent(context, PlaybackService::class.java))
            }.isSuccess
        }

        fun paused(context: Context) {
            runCatching { context.startService(Intent(context, PlaybackService::class.java).setAction(ACTION_PAUSE)) }
        }

        // A última notificação fica guardada: um início pendente sempre consegue chamar startForeground.
        fun stop(context: Context) {
            context.stopService(Intent(context, PlaybackService::class.java))
        }
    }
}
