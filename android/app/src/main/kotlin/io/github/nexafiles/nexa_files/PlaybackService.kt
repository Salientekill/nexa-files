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
 *
 * Tocar, pausar e parar passam todos por onStartCommand, em ordem. Cada chamada entra em primeiro
 * plano antes de sair dele, e stopSelf(startId) só desliga se não houver outro pedido na fila:
 * assim nenhum startForegroundService fica sem startForeground (o Android fecharia o app).
 */
class PlaybackService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = notification ?: return START_NOT_STICKY.also { stopSelf(startId) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(id, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(id, n)
        }
        val action = intent?.action ?: return START_NOT_STICKY
        // Pausado: solta o primeiro plano mas deixa a notificação (para dar play de novo). Parado: tira tudo.
        val remove = action == ACTION_STOP
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(if (remove) STOP_FOREGROUND_REMOVE else STOP_FOREGROUND_DETACH)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(remove)
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }

    companion object {
        private const val ACTION_PAUSE = "pause"
        private const val ACTION_STOP = "stop"
        private var notification: Notification? = null
        private var id = 0
        private var running = false

        /** Tocando: põe [n] em primeiro plano. Falso se o sistema não deixou (app em segundo plano). */
        fun playing(context: Context, notifId: Int, n: Notification): Boolean {
            notification = n
            id = notifId
            running = runCatching {
                ContextCompat.startForegroundService(context, Intent(context, PlaybackService::class.java))
            }.isSuccess
            return running
        }

        fun paused(context: Context, n: Notification) = send(context, ACTION_PAUSE, n)

        fun stop(context: Context) = send(context, ACTION_STOP, null)

        private fun send(context: Context, action: String, n: Notification?) {
            if (!running) return // nunca entrou em primeiro plano: nada a soltar
            if (n != null) notification = n
            running = false
            runCatching {
                ContextCompat.startForegroundService(context, Intent(context, PlaybackService::class.java).setAction(action))
            }
        }
    }
}
