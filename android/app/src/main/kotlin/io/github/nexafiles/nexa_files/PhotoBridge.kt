package io.github.nexafiles.nexa_files

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.graphics.pdf.PdfRenderer
import android.net.wifi.WifiNetworkSuggestion
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PersistableBundle
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import android.provider.ContactsContract
import android.provider.Settings
import android.text.StaticLayout
import android.text.TextPaint
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

/** O que as ferramentas de foto pedem ao Android: HEIC para JPG, rede Wi-Fi, contato, impressão, widget e aviso. */
class PhotoBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val io = Executors.newFixedThreadPool(2) // duas fotos de cada vez: cada uma ocupa muita memória
    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "jpeg" -> background(result) {
                    jpeg(
                        requireNotNull(call.argument("path")), requireNotNull(call.argument("out")),
                        requireNotNull(call.argument("quality")), requireNotNull(call.argument("side")),
                    )
                    null
                }
                "wifi" -> result.success(wifi(call))
                "copySecret" -> { copySecret(requireNotNull(call.argument("text"))); result.success(null) }
                "contact" -> { contact(call); result.success(null) }
                "print" -> print(call, result)
                "textPdf" -> background(result) {
                    textPdf(File(need(call, "path")), File(need(call, "out")), call.argument<Boolean>("mono") == true)
                    null
                }
                "widgetPhotos" -> background(result) {
                    PhotoWidget.save(activity, call.argument<List<String>>("favorites").orEmpty(), call.argument<List<String>>("hidden").orEmpty())
                    null
                }
                "widgetPin" -> result.success(PhotoWidget.pin(activity))
                "dayNotice" -> { PhotoDayJob.enable(activity, call.argument<Boolean>("on") == true); result.success(null) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("photos", e.message, null)
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            // Throwable: uma foto grande demais dá OutOfMemoryError, e isso não pode derrubar o app.
            val out = try {
                Result.success(work())
            } catch (e: Throwable) {
                Result.failure(e)
            }
            main.post { out.fold({ result.success(it) }, { result.error("photos", it.message, null) }) }
        }
    }

    private fun jpeg(path: String, out: String, quality: Int, side: Int) {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) { "HEIC: Android 9+" }
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(File(path))) { d, info, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            // Quem recusa HEIC costuma ignorar o perfil de cor também.
            d.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
            val longest = max(info.size.width, info.size.height)
            if (side in 1 until longest) {
                val k = side.toDouble() / longest
                d.setTargetSize(max(1, (info.size.width * k).roundToInt()), max(1, (info.size.height * k).roundToInt()))
            }
        }
        try {
            FileOutputStream(out).use { check(bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it)) { "JPEG" } }
        } finally {
            bitmap.recycle()
        }
    }

    /** Pede ao Android para guardar a rede; quem confirma é a pessoa. false: só dá para abrir a tela de Wi-Fi. */
    private fun wifi(call: MethodCall): Boolean {
        val name: String = requireNotNull(call.argument("name"))
        val password: String = call.argument<String>("password").orEmpty()
        val type: String = call.argument<String>("type").orEmpty()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && type != "WEP") {
            val network = runCatching {
                WifiNetworkSuggestion.Builder().setSsid(name).setIsHiddenSsid(call.argument<Boolean>("hidden") == true).apply {
                    if (password.isNotEmpty()) if (type == "SAE") setWpa3Passphrase(password) else setWpa2Passphrase(password)
                }.build()
            }.getOrNull()
            if (network != null) {
                activity.startActivity(
                    Intent(Settings.ACTION_WIFI_ADD_NETWORKS)
                        .putParcelableArrayListExtra(Settings.EXTRA_WIFI_NETWORK_LIST, arrayListOf(network)),
                )
                return true
            }
        }
        activity.startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
        return false
    }

    /** Copia sem mostrar a senha no balão do Android 13+. */
    private fun copySecret(text: String) {
        val clip = ClipData.newPlainText("", text)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(if (Build.VERSION.SDK_INT >= 33) ClipDescription.EXTRA_IS_SENSITIVE else "android.content.extra.IS_SENSITIVE", true)
        }
        activity.getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
    }

    private fun contact(call: MethodCall) {
        val phones = call.argument<List<String>>("phones").orEmpty()
        val mails = call.argument<List<String>>("mails").orEmpty()
        val intent = Intent(Intent.ACTION_INSERT, ContactsContract.Contacts.CONTENT_URI)
            .putExtra(ContactsContract.Intents.Insert.NAME, call.argument<String>("name"))
            .putExtra(ContactsContract.Intents.Insert.COMPANY, call.argument<String>("company"))
        listOf(
            ContactsContract.Intents.Insert.PHONE, ContactsContract.Intents.Insert.SECONDARY_PHONE,
            ContactsContract.Intents.Insert.TERTIARY_PHONE,
        ).zip(phones).forEach { (k, v) -> intent.putExtra(k, v) }
        listOf(ContactsContract.Intents.Insert.EMAIL, ContactsContract.Intents.Insert.SECONDARY_EMAIL)
            .zip(mails).forEach { (k, v) -> intent.putExtra(k, v) }
        activity.startActivity(intent)
    }

    /** Abre a tela de impressão com o PDF em "path". "width" e "height": o papel, em milímetros (0 = A4). */
    private fun need(call: MethodCall, key: String) = requireNotNull(call.argument<String>(key))

    /** O texto em páginas A4, para o papel. Linhas compridas quebram. */
    private fun textPdf(from: File, out: File, mono: Boolean) {
        val text = from.readText().replace("\t", "    ")
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = if (mono) 9f else 11f
            typeface = if (mono) Typeface.MONOSPACE else Typeface.DEFAULT
            color = Color.BLACK
        }
        val width = 595
        val height = 842
        val edge = 48f
        val room = height - 2 * edge
        val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, (width - 2 * edge).toInt())
            .setLineSpacing(0f, 1.15f).setIncludePad(false).build()
        val pdf = PdfDocument()
        try {
            var line = 0
            var number = 1
            while (line < layout.lineCount) {
                val top = layout.getLineTop(line)
                var end = line
                while (end < layout.lineCount && layout.getLineBottom(end) - top <= room) end++
                if (end == line) end++
                val page = pdf.startPage(PdfDocument.PageInfo.Builder(width, height, number++).create())
                page.canvas.apply {
                    // Só as linhas desta página: a de baixo não pode aparecer pela metade.
                    translate(edge, edge - top)
                    clipRect(0f, top.toFloat(), width - 2 * edge, layout.getLineBottom(end - 1).toFloat())
                    layout.draw(this)
                }
                pdf.finishPage(page)
                line = end
            }
            FileOutputStream(out).use { pdf.writeTo(it) }
        } finally {
            pdf.close()
        }
    }

    private fun print(call: MethodCall, result: MethodChannel.Result) {
        if (call.argument<Boolean>("document") != true) {
            print(call)
            return result.success(null)
        }
        // Um PDF com senha abriria a tela de impressão só para falhar nela.
        io.execute {
            val locked = try {
                PdfRenderer(ParcelFileDescriptor.open(File(need(call, "path")), ParcelFileDescriptor.MODE_READ_ONLY)).close()
                false
            } catch (e: SecurityException) {
                true
            } catch (e: Exception) {
                false // o Android decide na tela dele
            }
            main.post {
                if (locked) return@post result.error("locked", null, null)
                runCatching { print(call) }.fold({ result.success(null) }, { result.error("photos", it.message, null) })
            }
        }
    }

    private fun print(call: MethodCall) {
        val file = File(requireNotNull(call.argument<String>("path")))
        val name = call.argument<String>("name") ?: file.name
        val w = call.argument<Int>("width") ?: 0
        val h = call.argument<Int>("height") ?: 0
        val document = call.argument<Boolean>("document") == true
        val paper = if (w == 0 || h == 0 || w == 210 && h == 297) PrintAttributes.MediaSize.ISO_A4
        else if (w == 216 && h == 279) PrintAttributes.MediaSize.NA_LETTER
        else if (w == 102 && h == 152) PrintAttributes.MediaSize.NA_INDEX_4X6
        else PrintAttributes.MediaSize("nexa_${w}x$h", "${w / 10} × ${h / 10} cm", (w * 1000 / 25.4).roundToInt(), (h * 1000 / 25.4).roundToInt())
        val attributes = PrintAttributes.Builder().setMediaSize(paper)
            .setResolution(PrintAttributes.Resolution("photo", "300 dpi", 300, 300))
            .setMinMargins(PrintAttributes.Margins.NO_MARGINS).build()
        (activity.getSystemService(Context.PRINT_SERVICE) as PrintManager).print(name, FilePrint(file, name, document), attributes)
    }

    private class FilePrint(private val file: File, private val name: String, private val document: Boolean) : PrintDocumentAdapter() {
        override fun onLayout(
            old: PrintAttributes?, new: PrintAttributes, cancel: CancellationSignal, callback: LayoutResultCallback, extras: Bundle?,
        ) {
            if (cancel.isCanceled) return callback.onLayoutCancelled()
            val info = PrintDocumentInfo.Builder(name).setContentType(
                if (document) PrintDocumentInfo.CONTENT_TYPE_DOCUMENT else PrintDocumentInfo.CONTENT_TYPE_PHOTO,
            ).build()
            callback.onLayoutFinished(info, old != new)
        }

        override fun onWrite(
            pages: Array<out PageRange>, to: ParcelFileDescriptor, cancel: CancellationSignal, callback: WriteResultCallback,
        ) {
            try {
                file.inputStream().use { from -> FileOutputStream(to.fileDescriptor).use { from.copyTo(it) } }
                callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
            } catch (e: Exception) {
                callback.onWriteFailed(e.message)
            }
        }
    }
}
