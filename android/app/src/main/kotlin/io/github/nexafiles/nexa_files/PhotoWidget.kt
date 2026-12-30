package io.github.nexafiles.nexa_files

import android.annotation.SuppressLint
import android.app.Activity
import android.app.AlertDialog
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.media.ExifInterface
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.io.File
import java.text.DateFormat
import java.util.Calendar
import java.util.Date
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** As fotos do mesmo dia em outros anos. As mesmas regras de lib/core/memories.dart, para quando o app está fechado. */
object PhotoDay {
    class Photo(val path: String, val year: Int, val taken: Long)

    private val inName = Regex("""(?<!\d)((?:19|20)\d\d)([-_.]?)(0[1-9]|1[0-2])\2(0[1-9]|[12]\d|3[01])(?!\d)""")

    private inline fun images(context: Context, use: (path: String, taken: Long) -> Unit) {
        val columns = arrayOf(MediaStore.Images.Media.DATA, MediaStore.Images.Media.DATE_MODIFIED)
        context.contentResolver.query(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, columns, null, null, null)?.use {
            while (it.moveToNext()) use(it.getString(0) ?: continue, it.getLong(1) * 1000)
        }
    }

    private fun allowed(path: String, hidden: List<String>): Boolean {
        val low = path.lowercase()
        return "screenshot" !in low && "sticker" !in low && "/." !in low && hidden.none { path == it || path.startsWith("$it/") }
    }

    fun find(context: Context, hidden: List<String> = PhotoWidget.hidden(context)): List<Photo> {
        val now = Calendar.getInstance()
        val year = now.get(Calendar.YEAR)
        val month = now.get(Calendar.MONTH) + 1
        val day = now.get(Calendar.DAY_OF_MONTH)
        val leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        val days = if (month == 2 && day == 28 && !leap) setOf(28, 29) else setOf(day)
        val out = ArrayList<Photo>()
        val at = Calendar.getInstance()
        images(context) { path, taken ->
            val m = inName.find(path.substringAfterLast('/'))
            val (y, mo, d) = if (m != null) {
                listOf(m.groupValues[1].toInt(), m.groupValues[3].toInt(), m.groupValues[4].toInt())
            } else {
                at.timeInMillis = taken
                listOf(at.get(Calendar.YEAR), at.get(Calendar.MONTH) + 1, at.get(Calendar.DAY_OF_MONTH))
            }
            if (mo == month && d in days && y < year && allowed(path, hidden)) out.add(Photo(path, y, taken))
        }
        return out.sortedWith(compareByDescending<Photo> { it.year }.thenBy { it.taken })
    }

    /** Pastas com fotos, com a contagem, maiores primeiro. */
    fun albums(context: Context): List<Pair<String, Int>> {
        val hidden = PhotoWidget.hidden(context)
        val count = HashMap<String, Int>()
        images(context) { path, _ -> if (allowed(path, hidden)) count.merge(path.substringBeforeLast('/'), 1, Int::plus) }
        return count.toList().sortedByDescending { it.second }.take(40)
    }

    fun album(dir: String): List<Photo> = File(dir).listFiles()
        ?.filter { it.isFile && it.extension.lowercase() in setOf("jpg", "jpeg", "png", "webp", "heic", "heif") }
        ?.sortedByDescending { it.lastModified() }?.take(500)?.map { Photo(it.path, 0, it.lastModified()) }.orEmpty()

    fun ago(context: Context, year: Int): String {
        val n = Calendar.getInstance().get(Calendar.YEAR) - year
        return context.resources.getQuantityString(R.plurals.photo_years_ago, n, n)
    }

    /** A foto pequena o bastante para um widget ou aviso, já na posição certa. */
    fun picture(path: String, pixels: Int): Bitmap? = runCatching {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(File(path))) { d, info, _ ->
                d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val k = sqrt(pixels.toDouble() / (info.size.width.toDouble() * info.size.height))
                if (k < 1) d.setTargetSize(max(1, (info.size.width * k).toInt()), max(1, (info.size.height * k).toInt()))
            }
        } else {
            val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, o)
            var sample = 1
            while (o.outWidth.toLong() * o.outHeight / (sample * sample) > pixels) sample *= 2
            val b = BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
            val turn = when (ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
                3 -> 180f
                6 -> 90f
                8 -> 270f
                else -> 0f
            }
            if (turn == 0f) b else Bitmap.createBitmap(b, 0, 0, b.width, b.height, Matrix().apply { postRotate(turn) }, true)
        }
    }.getOrNull()

    fun open(context: Context, code: Int, path: String?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (path == null) {
            intent.setAction(IncomingBridge.ACTION_SHORTCUT).putExtra(IncomingBridge.EXTRA_TARGET, "day")
        } else {
            intent.setAction(IncomingBridge.ACTION_OPEN_PATH).putExtra(IncomingBridge.EXTRA_PATH, path)
                .putExtra(IncomingBridge.EXTRA_TOKEN, shortcutToken(context))
        }
        return PendingIntent.getActivity(context, code, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
}

/** Uma foto na tela inicial, que troca sozinha: "Neste dia", as favoritas ou um álbum. */
class PhotoWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = away(context, ids, next = true)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        away(context, intArrayOf(id), next = false)

    override fun onDeleted(context: Context, ids: IntArray) {
        prefs(context).edit().apply { ids.forEach { remove("src_$it").remove("n_$it") } }.apply()
    }

    private fun away(context: Context, ids: IntArray, next: Boolean) {
        val pending = goAsync()
        thread {
            try {
                ids.forEach { runCatching { draw(context, it, next) } }
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        const val DAY = "day"
        const val FAVORITES = "favorites"
        const val ALBUM = "album:"

        private fun prefs(context: Context) = context.getSharedPreferences("nexa_photo_widget", Context.MODE_PRIVATE)
        private fun list(context: Context, key: String) =
            prefs(context).getString(key, null).orEmpty().split('\n').filter { it.isNotEmpty() }

        fun hidden(context: Context) = list(context, "hidden")

        fun source(context: Context, id: Int, value: String) = prefs(context).edit().putString("src_$id", value).apply()

        /** O app manda as favoritas e o que está oculto sempre que mudam. */
        fun save(context: Context, favorites: List<String>, hidden: List<String>) {
            prefs(context).edit().putString("favorites", favorites.joinToString("\n"))
                .putString("hidden", hidden.joinToString("\n")).apply()
            val manager = AppWidgetManager.getInstance(context) ?: return
            manager.getAppWidgetIds(ComponentName(context, PhotoWidget::class.java))
                .forEach { runCatching { draw(context, it, next = false) } }
        }

        fun pin(context: Context) = StorageWidget.canPin(context) && AppWidgetManager.getInstance(context)
            .requestPinAppWidget(ComponentName(context, PhotoWidget::class.java), null, null)

        fun draw(context: Context, id: Int, next: Boolean) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val src = prefs(context).getString("src_$id", DAY)!!
            val hidden = hidden(context)
            fun favorites() = list(context, "favorites").filter { p -> File(p).isFile && hidden.none { p == it || p.startsWith("$it/") } }
                .map { PhotoDay.Photo(it, 0, File(it).lastModified()) }

            var title = ""
            var photos = when {
                src == DAY -> PhotoDay.find(context, hidden).also { title = context.getString(R.string.photo_day) }
                src == FAVORITES -> favorites().also { title = context.getString(R.string.photo_favorites) }
                else -> src.removePrefix(ALBUM).let { dir ->
                    title = dir.substringAfterLast('/')
                    if (hidden.any { dir == it || dir.startsWith("$it/") }) emptyList() else PhotoDay.album(dir)
                }
            }
            val day = src == DAY && photos.isNotEmpty()
            // Dia sem lembrança: as favoritas; sem elas, um convite.
            if (src == DAY && photos.isEmpty()) {
                photos = favorites()
                title = context.getString(R.string.photo_favorites)
            }

            val n = prefs(context).getInt("n_$id", -1) + if (next) 1 else 0
            prefs(context).edit().putInt("n_$id", max(0, n)).apply()

            val o = manager.getAppWidgetOptions(id)
            val density = context.resources.displayMetrics.density
            val w = (o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 300) * density
            val h = (o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 200) * density
            val v = RemoteViews(context.packageName, R.layout.widget_photo)
            var bitmap: Bitmap? = null
            var photo: PhotoDay.Photo? = null
            // Uma foto estragada não pode deixar o widget vazio: tenta as seguintes.
            for (i in 0 until min(4, photos.size)) {
                photo = photos[(max(0, n) + i) % photos.size]
                bitmap = PhotoDay.picture(photo.path, 1_400_000)
                if (bitmap != null) break
            }
            val shown = bitmap != null && photo != null
            v.setViewVisibility(R.id.photo_picture, if (shown) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.photo_empty, if (shown) View.GONE else View.VISIBLE)
            if (shown) {
                v.setImageViewBitmap(R.id.photo_picture, round(context, bitmap!!, w, h))
                val date = DateFormat.getDateInstance(DateFormat.SHORT, context.resources.configuration.locales[0])
                v.setTextViewText(R.id.photo_title, title)
                v.setTextViewText(
                    R.id.photo_text,
                    if (day) "${PhotoDay.ago(context, photo!!.year)} · ${photo.year}" else date.format(Date(photo!!.taken)),
                )
                v.setContentDescription(R.id.photo_picture, title)
                v.setOnClickPendingIntent(R.id.photo_root, PhotoDay.open(context, 9000 + id, if (day) null else photo.path))
            } else {
                v.setTextViewText(R.id.photo_title, context.getString(R.string.photo_widget))
                v.setTextViewText(R.id.photo_text, context.getString(R.string.photo_widget_empty))
                v.setOnClickPendingIntent(R.id.photo_root, PhotoDay.open(context, 9000 + id, null))
            }
            manager.updateAppWidget(id, v)
        }

        /** A foto cobrindo o espaço, com os cantos do sistema e uma sombra embaixo, por trás do texto. */
        private fun round(context: Context, photo: Bitmap, width: Float, height: Float): Bitmap {
            val k = min(1f, sqrt(900_000f / (width * height))) // o Android recusa widgets com imagens grandes demais
            val w = max(1, (width * k).toInt())
            val h = max(1, (height * k).toInt())
            val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(out)
            val fit = max(w / photo.width.toFloat(), h / photo.height.toFloat())
            val radius = k * if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.resources.getDimension(android.R.dimen.system_app_widget_background_radius)
            } else {
                22 * context.resources.displayMetrics.density
            }
            val box = RectF(0f, 0f, w.toFloat(), h.toFloat())
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            paint.shader = BitmapShader(photo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply {
                    setScale(fit, fit)
                    // Um pouco acima do meio: nas fotos em pé é onde estão os rostos.
                    postTranslate((w - photo.width * fit) / 2, (h - photo.height * fit) * .4f)
                })
            }
            canvas.drawRoundRect(box, radius, radius, paint)
            paint.shader = LinearGradient(0f, h * .5f, 0f, h.toFloat(), 0, 0xB3000000.toInt(), Shader.TileMode.CLAMP)
            canvas.drawRoundRect(box, radius, radius, paint)
            return out
        }
    }
}

/** Escolha do que o widget mostra; abre ao colocá-lo e, depois, ao segurar nele e tocar em ajustar. */
class PhotoWidgetSetup : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        setResult(RESULT_CANCELED)
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) return finish()
        setResult(RESULT_CANCELED, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        ask(arrayOf(getString(R.string.photo_day), getString(R.string.photo_favorites), getString(R.string.photo_album))) {
            when (it) {
                0 -> done(id, PhotoWidget.DAY)
                1 -> done(id, PhotoWidget.FAVORITES)
                else -> thread {
                    val albums = PhotoDay.albums(this)
                    runOnUiThread {
                        if (isDestroyed) return@runOnUiThread
                        ask(albums.map { (dir, n) -> "${dir.substringAfterLast('/')} · $n" }.toTypedArray()) { i ->
                            done(id, PhotoWidget.ALBUM + albums[i].first)
                        }
                    }
                }
            }
        }
    }

    private fun ask(items: Array<String>, pick: (Int) -> Unit) {
        AlertDialog.Builder(this).setTitle(R.string.photo_widget_pick)
            .setItems(items) { _, i -> pick(i) }.setOnCancelListener { finish() }.show()
    }

    private fun done(id: Int, source: String) {
        PhotoWidget.source(this, id, source)
        val app = applicationContext
        thread { runCatching { PhotoWidget.draw(app, id, next = true) } }
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        finish()
    }
}

/** De manhã, avisa se há fotos deste dia em outros anos. Só para quem ligou o aviso. */
class PhotoDayJob : JobService() {
    override fun onStartJob(p: JobParameters): Boolean {
        thread {
            runCatching { notifyDay() }
            // Primeiro encerra este: agendar com o mesmo número um trabalho em andamento o interrompe.
            jobFinished(p, false)
            schedule(applicationContext)
        }
        return true
    }

    override fun onStopJob(p: JobParameters) = true

    @SuppressLint("MissingPermission") // areNotificationsEnabled() cobre a permissão negada
    private fun notifyDay() {
        val manager = NotificationManagerCompat.from(this)
        if (!manager.areNotificationsEnabled()) return
        val photos = PhotoDay.find(this)
        val first = photos.firstOrNull() ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.photo_day), NotificationManager.IMPORTANCE_LOW),
            )
        }
        val picture = PhotoDay.picture(first.path, 500_000)
        val text = "${PhotoDay.ago(this, first.year)} · " + resources.getQuantityString(R.plurals.photo_count, photos.size, photos.size)
        val b = NotificationCompat.Builder(this, CHANNEL).setSmallIcon(R.drawable.ic_stat_nexa)
            .setContentTitle(getString(R.string.photo_day)).setContentText(text).setAutoCancel(true)
            // Fora da tela de bloqueio: é uma foto da pessoa.
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setContentIntent(PhotoDay.open(this, 8999, null))
        if (picture != null) {
            b.setLargeIcon(picture)
                .setStyle(NotificationCompat.BigPictureStyle().bigPicture(picture).bigLargeIcon(null as Bitmap?))
        }
        manager.notify(ID, b.build())
    }

    companion object {
        private const val CHANNEL = "photo_day"
        private const val ID = 7303
        private const val HOUR = 9

        fun enable(context: Context, on: Boolean) {
            val jobs = context.getSystemService(JobScheduler::class.java)
            if (!on) return jobs.cancel(ID)
            if (jobs.allPendingJobs.none { it.id == ID }) schedule(context)
        }

        private fun schedule(context: Context) {
            val now = Calendar.getInstance()
            val next = (now.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, HOUR)
                set(Calendar.MINUTE, 0)
                if (!after(now)) add(Calendar.DAY_OF_YEAR, 1)
            }
            val wait = next.timeInMillis - now.timeInMillis
            context.getSystemService(JobScheduler::class.java).schedule(
                JobInfo.Builder(ID, ComponentName(context, PhotoDayJob::class.java))
                    .setMinimumLatency(wait).setOverrideDeadline(wait + 2 * 60 * 60 * 1000L).setPersisted(true).build(),
            )
        }
    }
}
