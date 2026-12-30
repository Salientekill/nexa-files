package io.github.nexafiles.nexa_files

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.view.View
import android.widget.RemoteViews
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Widget da tela inicial: espaço livre, com a cor por nível de `usageColor` (common.dart), e atalhos que entram pelo
 * mesmo caminho dos atalhos do ícone (IncomingBridge -> incoming_handler.dart).
 */
class StorageWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        draw(context, manager, id)

    private class Shortcut(val target: String, val name: Int, val view: Int, val label: Int)

    companion object {
        private const val PREFS = "nexa_widget"
        private const val AMBER = 0xFFF5A524.toInt()
        private const val RED = 0xFFE5484D.toInt()
        private const val BLUE = 0xFF6CB4FF.toInt()
        private val shortcuts = listOf(
            Shortcut("search", R.string.widget_search, R.id.widget_search, R.id.widget_label_search),
            Shortcut("downloads", R.string.widget_downloads, R.id.widget_downloads, R.id.widget_label_downloads),
            Shortcut("photos", R.string.widget_photos, R.id.widget_photos, R.id.widget_label_photos),
            Shortcut("clean", R.string.widget_clean, R.id.widget_clean, R.id.widget_label_clean),
        )

        /** Tema e cor escolhidos no app. [mode]: "system", "light" ou "dark". */
        fun style(context: Context, mode: String, light: Int, dark: Int) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("mode", mode).putInt("light", light).putInt("dark", dark).apply()
            refresh(context)
        }

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            manager.getAppWidgetIds(ComponentName(context, StorageWidget::class.java)).forEach { draw(context, manager, it) }
        }

        fun canPin(context: Context) = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            AppWidgetManager.getInstance(context)?.isRequestPinAppWidgetSupported == true

        /** O launcher mostra a própria confirmação. */
        fun pin(context: Context) = canPin(context) && AppWidgetManager.getInstance(context)
            .requestPinAppWidget(ComponentName(context, StorageWidget::class.java), null, null)

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            // Em pé, o Android informa a menor largura e a maior altura do espaço.
            val options = manager.getAppWidgetOptions(id)
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 300
            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            // Anel, margens e "78,7 GB livres" ocupam 172; cada atalho, 48.
            val fit = ((width - 172) / 48).coerceIn(0, shortcuts.size)
            val tall = height >= 130 && width >= 220
            val layout = when {
                tall -> R.layout.widget_tall
                height >= 110 && width < 220 -> R.layout.widget_square
                fit > 0 -> R.layout.widget_wide
                else -> R.layout.widget_small
            }
            val v = RemoteViews(context.packageName, layout)

            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val mode = prefs.getString("mode", "system")
            val night = when (mode) {
                "dark" -> true
                "light" -> false
                else -> context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
                    Configuration.UI_MODE_NIGHT_YES
            }
            if (mode != "system") paint(context, v, night, layout == R.layout.widget_tall)

            // Os mesmos números do app: lib/core/platform_bridge.dart e format.dart.
            val stat = runCatching { StatFs(Environment.getExternalStorageDirectory().path) }.getOrNull()
            val total = stat?.totalBytes ?: 0
            if (stat != null && total > 0) {
                val used = (total - stat.availableBytes).toDouble() / total
                val percent = (used * 100).roundToInt()
                val color = when {
                    percent >= 90 -> RED
                    percent >= 70 -> AMBER
                    else -> prefs.getInt(if (night) "dark" else "light", BLUE)
                }
                v.setImageViewBitmap(R.id.widget_ring, ring(context, used.toFloat(), color))
                v.setTextViewText(R.id.widget_percent, "$percent%")
                v.setTextViewText(R.id.widget_free, context.getString(R.string.widget_free, bytes(stat.availableBytes)))
            }

            // Pelo app, e não pelo layout: quem monta o layout é o launcher, no idioma do sistema.
            v.setTextViewText(R.id.widget_title, context.getString(R.string.widget_title))
            v.setOnClickPendingIntent(R.id.widget_root, open(context, "analysis"))
            if (layout == R.layout.widget_tall || layout == R.layout.widget_wide) {
                shortcuts.forEachIndexed { i, s ->
                    val shown = layout == R.layout.widget_tall || i < fit
                    v.setViewVisibility(s.view, if (shown) View.VISIBLE else View.GONE)
                    if (!shown) return@forEachIndexed
                    val name = context.getString(s.name)
                    if (layout == R.layout.widget_tall) v.setTextViewText(s.label, name) else v.setContentDescription(s.view, name)
                    v.setOnClickPendingIntent(s.view, open(context, s.target))
                }
            }
            manager.updateAppWidget(id, v)
        }

        /** Tema fixo no app: não segue o do sistema, que é o que as cores do layout fazem. */
        private fun paint(context: Context, v: RemoteViews, night: Boolean, tall: Boolean) {
            v.setInt(R.id.widget_root, "setBackgroundResource", if (night) R.drawable.widget_bg_dark else R.drawable.widget_bg_light)
            val text = context.getColor(if (night) R.color.widget_text_dark else R.color.widget_text_light)
            val muted = context.getColor(if (night) R.color.widget_muted_dark else R.color.widget_muted_light)
            v.setTextColor(R.id.widget_percent, text)
            v.setTextColor(R.id.widget_title, text)
            v.setTextColor(R.id.widget_free, muted)
            if (tall) shortcuts.forEach { v.setTextColor(it.label, text) }
        }

        private fun ring(context: Context, fraction: Float, color: Int): Bitmap {
            val px = (64 * context.resources.displayMetrics.density).toInt()
            val stroke = px * .105f
            val bitmap = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val box = RectF(stroke / 2, stroke / 2, px - stroke / 2, px - stroke / 2)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = stroke
                strokeCap = Paint.Cap.ROUND
            }
            paint.color = 0x40808080 // trilho: aparece no claro e no escuro
            canvas.drawOval(box, paint)
            paint.color = color
            canvas.drawArc(box, -90f, 360 * fraction.coerceIn(0f, 1f), false, paint)
            return bitmap
        }

        /** Como o app escreve os tamanhos (o Formatter do Android conta de mil em mil). */
        fun bytes(n: Long): String {
            var value = n / 1024.0
            var unit = 0
            val units = listOf("KB", "MB", "GB", "TB")
            while (value >= 1024 && unit < units.size - 1) {
                value /= 1024
                unit++
            }
            return String.format(Locale.getDefault(), if (value >= 100) "%.0f %s" else "%.1f %s", value, units[unit])
        }

        private fun open(context: Context, target: String): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(IncomingBridge.ACTION_SHORTCUT)
                .putExtra(IncomingBridge.EXTRA_TARGET, target)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            // Um código por atalho: os extras não distinguem um PendingIntent do outro.
            return PendingIntent.getActivity(
                context, target.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
