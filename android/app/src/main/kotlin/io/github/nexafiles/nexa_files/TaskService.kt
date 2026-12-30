package io.github.nexafiles.nexa_files

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.content.ContextCompat

/**
 * Serviço em primeiro plano enquanto há cópia, download, envio ou servidor ligado: sem ele o Android fecha o app no
 * meio da tarefa quando a pessoa vai para outro app. Também segura o processador acordado com a tela desligada.
 * Só segura a notificação da tarefa (montada no NotifyBridge); o trabalho continua no motor Dart.
 *
 * Tudo aqui roda na thread principal. Quem chama startForegroundService sempre recebe um startForeground, mesmo que
 * a tarefa acabe antes de o serviço nascer: sem isso o Android fecharia o app.
 */
class TaskService : Service() {
    private var anchor = 0 // notificação presa ao serviço
    private var wake: PowerManager.WakeLock? = null
    private var wifi: WifiManager.WifiLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        val first = held.entries.firstOrNull()
        enter(first?.key ?: SPARE_ID, first?.value ?: spare ?: return START_NOT_STICKY.also { stopSelf() })
        if (first == null) leave(keep = false) else awake()
        return START_NOT_STICKY
    }

    private fun enter(id: Int, n: Notification) {
        anchor = id
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(id, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(id, n)
        }
    }

    /** Processador acordado só enquanto alguma tarefa anda: com todas pausadas ou na fila ele pode dormir. */
    private fun awake() {
        if (idle.containsAll(held.keys)) {
            sleep()
            return
        }
        if (wake != null) return
        wake = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "nexa:tarefa")
            .apply { acquire(MAX_MS) }
        // Com a tela apagada o Wi-Fi economiza e atrasa os pacotes: a TV ou o PC do outro lado desistiria.
        @Suppress("DEPRECATION")
        wifi = (applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager)
            .createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "nexa:tarefa").apply { acquire() }
    }

    private fun sleep() {
        wake?.let { if (it.isHeld) it.release() }
        wake = null
        wifi?.let { if (it.isHeld) it.release() }
        wifi = null
    }

    /** [keep]: a notificação fica (vai virar "concluído"); senão sai junto. */
    private fun leave(keep: Boolean) {
        stopForeground(if (keep) STOP_FOREGROUND_DETACH else STOP_FOREGROUND_REMOVE)
        instance = null
        running = false
        stopSelf()
    }

    override fun onDestroy() {
        sleep()
        if (instance === this) {
            instance = null
            running = false
        }
        super.onDestroy()
    }

    /** Android 15+: este tipo de serviço tem 6 horas por dia. A tarefa segue, só perde a proteção. */
    override fun onTimeout(startId: Int, fgsType: Int) = leave(keep = true)

    companion object {
        private const val SPARE_ID = 7002
        private const val MAX_MS = 6 * 60 * 60 * 1000L
        private val held = LinkedHashMap<Int, Notification>()
        private val idle = mutableSetOf<Int>() // das que estão em [held], as paradas
        private var spare: Notification? = null
        private var instance: TaskService? = null
        private var running = false

        /** A tarefa [id] existe, com a notificação [n]. [idle]: está pausada ou esperando na fila. */
        fun hold(context: Context, id: Int, n: Notification, idle: Boolean) {
            held[id] = n
            spare = n
            if (idle) this.idle.add(id) else this.idle.remove(id)
            instance?.awake()
            if (running) return
            // Falha se o app já não está na tela: a tarefa segue sem a proteção, como era antes.
            running = runCatching {
                ContextCompat.startForegroundService(context, Intent(context, TaskService::class.java))
            }.isSuccess
        }

        /** A tarefa [id] acabou. [keep]: a notificação dela continua, com o resultado. Chamar antes de mostrá-lo. */
        fun release(id: Int, keep: Boolean) {
            idle.remove(id)
            if (held.remove(id) == null) return
            val s = instance ?: return // ainda nascendo: onStartCommand vê a lista vazia e sai
            val next = held.entries.firstOrNull()
            when {
                next == null -> s.leave(keep)
                s.anchor == id -> s.enter(next.key, next.value)
            }
            if (next != null) s.awake()
        }

        fun releaseAll() {
            held.clear()
            idle.clear()
            instance?.leave(keep = false)
        }
    }
}
