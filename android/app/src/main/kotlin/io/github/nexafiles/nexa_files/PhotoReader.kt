package io.github.nexafiles.nexa_files

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Lê o texto das fotos (lib/core/photo_index.dart) com o app aberto ou fechado. Uma tarefa própria, e não o
 * WorkManager das outras: quando o Android abre o processo só para a tarefa, o WorkManager a troca de agendador, e o
 * processo é congelado em 10 segundos.
 */
class PhotoReader : JobService() {
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var params: JobParameters? = null // null = o Android já deu a tarefa por encerrada

    override fun onStartJob(p: JobParameters): Boolean {
        if (current != null) return false // uma de cada vez: a outra já está lendo o que falta
        current = this
        params = p
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        val e = FlutterEngine(applicationContext).also { engine = it }
        channel = MethodChannel(e.dartExecutor.binaryMessenger, "nexa/photo_reader").also {
            it.setMethodCallHandler { call, result ->
                result.success(null)
                if (call.method == "done") Handler(Looper.getMainLooper()).post { finish() }
            }
        }
        e.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(
                loader.findAppBundlePath(), "package:nexa_files/core/photo_index.dart", "photoReaderMain",
            ),
        )
        return true
    }

    /** O Android quer o aparelho de volta (saiu do carregador, tempo esgotado). O Dart larga a foto atual e avisa. */
    override fun onStopJob(p: JobParameters): Boolean {
        params = null
        halt()
        return p.jobId == NIGHTLY
    }

    private fun halt() = channel?.invokeMethod("stop", null)

    private fun finish() {
        engine?.destroy()
        engine = null
        channel = null
        if (current === this) current = null
        params?.let { jobFinished(it, false) }
        params = null
    }

    companion object {
        private const val NIGHTLY = 7301
        private const val NOW = 7302
        private var current: PhotoReader? = null

        val running get() = current != null

        private fun scheduler(context: Context) = context.getSystemService(JobScheduler::class.java)
        private fun job(context: Context, id: Int) = JobInfo.Builder(id, ComponentName(context, PhotoReader::class.java))

        /** Com o celular carregando e parado. O Android dá alguns minutos por vez; o que faltar fica para a próxima. */
        fun enable(context: Context, on: Boolean) {
            if (!on) {
                scheduler(context).cancel(NIGHTLY)
                return stop(context)
            }
            if (scheduler(context).allPendingJobs.any { it.id == NIGHTLY }) return // reagendar recomeçaria a espera
            scheduler(context).schedule(
                job(context, NIGHTLY).setRequiresCharging(true).setRequiresDeviceIdle(true)
                    .setPeriodic(30 * 60 * 1000L).setPersisted(true).build(),
            )
        }

        fun now(context: Context) {
            if (!running) scheduler(context).schedule(job(context, NOW).setOverrideDeadline(0).build())
        }

        fun stop(context: Context) {
            scheduler(context).cancel(NOW)
            current?.halt()
        }
    }
}
