package io.github.nexafiles.nexa_files

import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import kotlin.math.roundToInt

/**
 * Avisa quando o armazenamento chega a 90%, no máximo uma vez por semana. O que dá para liberar é o que a última análise
 * do app achou; sem análise recente, o aviso só diz quanto resta.
 */
class SpaceNotice : JobService() {
    override fun onStartJob(p: JobParameters): Boolean {
        runCatching { check(this) }
        return false // uma leitura e pronto
    }

    override fun onStopJob(p: JobParameters) = false

    /** "Agora não": some, e a contagem da semana já está valendo. */
    class Dismiss : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = NotificationManagerCompat.from(context).cancel(ID)
    }

    companion object {
        private const val ID = 7304
        private const val CHANNEL = "space"
        private const val FULL = 90
        private const val WEEK = 7 * 24 * 60 * 60 * 1000L
        private const val EVERY = 12 * 60 * 60 * 1000L

        private fun prefs(context: Context) = context.getSharedPreferences("nexa_space", Context.MODE_PRIVATE)

        fun enable(context: Context, on: Boolean) {
            val jobs = context.getSystemService(JobScheduler::class.java)
            if (!on) {
                NotificationManagerCompat.from(context).cancel(ID)
                return jobs.cancel(ID)
            }
            if (jobs.allPendingJobs.any { it.id == ID }) return // reagendar recomeçaria a espera
            jobs.schedule(
                JobInfo.Builder(ID, ComponentName(context, SpaceNotice::class.java)).setPeriodic(EVERY).setPersisted(true).build(),
            )
        }

        /** O que a análise do app achou: [bytes] a liberar e os três maiores motivos, já em palavras. */
        fun found(context: Context, bytes: Long, what: String) =
            prefs(context).edit().putLong("bytes", bytes).putString("what", what).putLong("at", System.currentTimeMillis()).apply()

        @SuppressLint("MissingPermission") // areNotificationsEnabled() cobre a permissão negada
        fun check(context: Context) {
            val manager = NotificationManagerCompat.from(context)
            if (!manager.areNotificationsEnabled()) return
            val stat = StatFs(Environment.getExternalStorageDirectory().path)
            if (stat.totalBytes <= 0) return
            val percent = ((stat.totalBytes - stat.availableBytes) * 100.0 / stat.totalBytes).roundToInt()
            val prefs = prefs(context)
            val now = System.currentTimeMillis()
            if (percent < FULL) return manager.cancel(ID) // liberou espaço por outro caminho
            // Relógio atrasado depois do aviso: sem o segundo teste, ele nunca mais voltaria.
            if (now - prefs.getLong("shown", 0) in 0 until WEEK) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(CHANNEL, context.getString(R.string.space_channel), NotificationManager.IMPORTANCE_DEFAULT),
                )
            }
            val left = context.getString(R.string.space_left, StorageWidget.bytes(stat.availableBytes))
            val bytes = prefs.getLong("bytes", 0)
            val what = prefs.getString("what", null).orEmpty()
            val text = if (bytes > 50L * 1024 * 1024 && what.isNotEmpty() && now - prefs.getLong("at", 0) < 2 * WEEK) {
                left + " " + context.getString(R.string.space_free, StorageWidget.bytes(bytes), what)
            } else {
                left
            }
            val open = PendingIntent.getActivity(
                context, ID,
                Intent(context, MainActivity::class.java).setAction(IncomingBridge.ACTION_SHORTCUT)
                    .putExtra(IncomingBridge.EXTRA_TARGET, "analysis").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val later = PendingIntent.getBroadcast(
                context, ID, Intent(context, Dismiss::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val title = context.getString(R.string.space_title, percent)
            val full = RemoteViews(context.packageName, R.layout.notice_space).apply {
                setTextViewText(R.id.space_title, title)
                setTextViewText(R.id.space_text, text)
                setProgressBar(R.id.space_bar, 100, percent, false)
            }
            manager.notify(
                ID,
                NotificationCompat.Builder(context, CHANNEL).setSmallIcon(R.drawable.ic_stat_nexa)
                    .setContentTitle(title).setContentText(text)
                    .setStyle(NotificationCompat.DecoratedCustomViewStyle()).setCustomBigContentView(full)
                    .setColor(0xFFE5484D.toInt()).setAutoCancel(true).setContentIntent(open)
                    .addAction(0, context.getString(R.string.space_see), open)
                    .addAction(0, context.getString(R.string.space_later), later).build(),
            )
            prefs.edit().putLong("shown", now).apply()
        }
    }
}
