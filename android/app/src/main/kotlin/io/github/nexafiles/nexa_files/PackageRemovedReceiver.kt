package io.github.nexafiles.nexa_files

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONObject
import java.io.File

/**
 * App desinstalado que deixou Android/{data,media,obb}/pacote: guarda o pacote e avisa. Ao abrir, o Dart
 * pega a lista ("takeRemoved" no canal nexa/apps) e oferece apagar as pastas.
 */
class PackageRemovedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_PACKAGE_FULLY_REMOVED) return
        val pkg = intent.data?.schemeSpecificPart ?: return
        if (!PACKAGE.matches(pkg) || !wanted(context) || leftovers(pkg).isEmpty()) return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit().putStringSet(KEY, (prefs.getStringSet(KEY, emptySet()) ?: emptySet()) + pkg).apply()
        notify(context, pkg)
    }

    /** A opção fica no settings.json do Dart; sem arquivo ou ilegível, vale o padrão (ligada). */
    private fun wanted(context: Context): Boolean = runCatching {
        JSONObject(File(context.filesDir, "settings.json").readText())
            .optJSONObject("settings")?.optBoolean("offerCleanAppFolders", true)
    }.getOrNull() ?: true

    @Suppress("MissingPermission") // areNotificationsEnabled() cobre o POST_NOTIFICATIONS negado
    private fun notify(context: Context, pkg: String) {
        val nm = NotificationManagerCompat.from(context)
        if (!nm.areNotificationsEnabled()) return // sem aviso: o Dart pergunta na próxima abertura igual
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.getSystemService(NotificationManager::class.java)
                .createNotificationChannel(NotificationChannel(CH_CLEAN, context.getString(R.string.channel_cleanup), NotificationManager.IMPORTANCE_LOW))
        }
        // Explícito + imutável: só abre a MainActivity; ninguém consegue trocar o destino.
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val n = NotificationCompat.Builder(context, CH_CLEAN)
            .setSmallIcon(R.drawable.ic_stat_nexa)
            .setContentTitle(context.getString(R.string.leftovers_title))
            .setContentText(context.getString(R.string.leftovers_text, pkg))
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        nm.notify(NOTIFY_ID, n)
    }

    companion object {
        const val PREFS = "nexa_removed_apps"
        const val KEY = "packages"
        private const val CH_CLEAN = "cleanup"
        private const val NOTIFY_ID = 7_314
        private val PACKAGE = Regex("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z0-9_]+)+$")

        @Suppress("DEPRECATION") // caminho real do armazenamento principal (o app tem acesso a todos os arquivos)
        fun leftovers(pkg: String): List<String> = listOf("data", "media", "obb")
            .map { File(Environment.getExternalStorageDirectory(), "Android/$it/$pkg") }
            .filter { runCatching { it.isDirectory }.getOrDefault(false) }
            .map { it.path }

        /** Pacotes removidos desde a última leitura (e esquece a lista). */
        fun take(context: Context): List<String> {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val list = prefs.getStringSet(KEY, emptySet())?.toList() ?: emptyList()
            prefs.edit().remove(KEY).apply()
            NotificationManagerCompat.from(context).cancel(NOTIFY_ID)
            // Reinstalado nesse meio-tempo: a pasta voltou a ter dono.
            return list.filter { runCatching { context.packageManager.getApplicationInfo(it, 0) }.isFailure }
        }
    }
}
