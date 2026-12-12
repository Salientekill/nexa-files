package io.github.nexafiles.nexa_files

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Vigia da thread principal: um "batimento" é postado nela a cada [PERIOD_MS]; se ficar [STALL_MS]
 * sem ser atendido, grava a pilha da thread principal em diag/watchdog.log. Com a thread de UI do
 * Flutter unida à principal, isso também pega código Dart longo (a pilha mostra libapp/libflutter).
 * Só nomes de métodos vão para o log: nada de conteúdo de arquivos.
 */
class MainThreadWatchdog(context: Context) : Thread("nexa-watchdog") {
    private val main = Handler(Looper.getMainLooper())
    private val log = File(File(context.filesDir, "diag"), "watchdog.log")

    @Volatile private var lastBeat = SystemClock.uptimeMillis()

    init {
        isDaemon = true
        priority = MIN_PRIORITY
    }

    override fun run() {
        var reported = 0L // início do travamento já registrado (um registro por travamento)
        while (!isInterrupted) {
            main.post { lastBeat = SystemClock.uptimeMillis() }
            try {
                sleep(PERIOD_MS)
            } catch (_: InterruptedException) {
                return
            }
            val stalled = SystemClock.uptimeMillis() - lastBeat
            if (stalled >= STALL_MS && reported != lastBeat) {
                reported = lastBeat
                write(stalled)
            }
        }
    }

    private fun write(stalledMs: Long) {
        val stack = Looper.getMainLooper().thread.stackTrace.joinToString("\n") { "    at $it" }
        val time = SimpleDateFormat("yyyy-MM-dd HH:mm:ss.SSS", Locale.US).format(Date())
        try {
            log.parentFile?.mkdirs()
            if (log.length() > MAX_BYTES) log.renameTo(File(log.parentFile, "watchdog.log.1"))
            log.appendText("$time main thread blocked ${stalledMs}ms\n$stack\n\n")
        } catch (e: Exception) {
            android.util.Log.w("NexaWatchdog", "Falha ao gravar o diagnóstico", e)
        }
    }

    companion object {
        const val PERIOD_MS = 500L
        const val STALL_MS = 2000L
        const val MAX_BYTES = 256 * 1024L
    }
}
