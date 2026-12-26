package io.github.nexafiles.nexa_files

import android.annotation.SuppressLint
import android.app.Activity
import android.app.PendingIntent
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * Botões do Nexa no painel rápido (a barra que se puxa do topo). Só abrem telas do app, pelo mesmo caminho dos atalhos
 * do ícone; o Android cria o serviço quando o painel aparece e o desfaz depois.
 */
abstract class NexaTile(private val target: String) : TileService() {
    override fun onTileAdded() = QuickTiles.mark(this, target, true)
    override fun onTileRemoved() = QuickTiles.mark(this, target, false)

    override fun onStartListening() {
        QuickTiles.mark(this, target, true)
        qsTile?.apply {
            state = Tile.STATE_INACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) subtitle = getString(R.string.tile_app)
            updateTile()
        }
    }

    // Com o celular bloqueado, pede a senha dele antes: "Ver no PC" dá acesso aos arquivos.
    override fun onClick() = if (isLocked) unlockAndRun { open() } else open()

    @SuppressLint("StartActivityAndCollapseDeprecated")
    @Suppress("DEPRECATION")
    private fun open() {
        val intent = Intent(this, MainActivity::class.java)
            .setAction(IncomingBridge.ACTION_SHORTCUT)
            .putExtra(IncomingBridge.EXTRA_TARGET, target)
            .putExtra(IncomingBridge.EXTRA_TOKEN, shortcutToken(this))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(
                PendingIntent.getActivity(
                    this, "tile:$target".hashCode(), intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        } else {
            startActivityAndCollapse(intent)
        }
    }
}

class ScanTile : NexaTile("scan")
class PcTile : NexaTile("pc")
class CleanTile : NexaTile("clean")
class SendTile : NexaTile("send")

object QuickTiles {
    private class Info(val service: Class<out NexaTile>, val label: Int, val icon: Int)

    private val tiles = mapOf(
        "scan" to Info(ScanTile::class.java, R.string.tile_scan, R.drawable.tile_scan),
        "pc" to Info(PcTile::class.java, R.string.tile_pc, R.drawable.tile_pc),
        "clean" to Info(CleanTile::class.java, R.string.tile_clean, R.drawable.tile_clean),
        "send" to Info(SendTile::class.java, R.string.tile_send, R.drawable.tile_send),
    )

    private fun prefs(context: Context) = context.getSharedPreferences("nexa_tiles", Context.MODE_PRIVATE)

    fun mark(context: Context, target: String, on: Boolean) {
        if (prefs(context).getBoolean(target, false) != on) prefs(context).edit().putBoolean(target, on).apply()
    }

    /** Os que já estão no painel. O Android não tem como perguntar: vale o último aviso que ele deu. */
    fun added(context: Context): List<String> = tiles.keys.filter { prefs(context).getBoolean(it, false) }

    /** O app pode pedir para pôr o botão? Antes do Android 13, só a pessoa, na edição do painel. */
    fun canAsk() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU

    /** Mostra a pergunta do Android. [done] recebe se o botão está no painel. */
    fun ask(activity: Activity, target: String, done: (Boolean) -> Unit) {
        val tile = tiles[target]
        if (tile == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return done(false)
        val bar = activity.getSystemService(StatusBarManager::class.java) ?: return done(false)
        bar.requestAddTileService(
            ComponentName(activity, tile.service),
            activity.getString(tile.label),
            Icon.createWithResource(activity, tile.icon),
            activity.mainExecutor,
        ) { code ->
            val on = code == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED ||
                code == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED
            if (on) mark(activity, target, true)
            done(on)
        }
    }
}
