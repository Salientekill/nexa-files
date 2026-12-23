package io.github.nexafiles.nexa_files

import android.content.Context
import android.view.Surface
import android.view.View
import androidx.camera.core.AspectRatio
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class ScanCameraFactory(private val activity: FlutterFragmentActivity, private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        ScanCamera(activity, MethodChannel(messenger, "nexa/scan_camera_$viewId"))
}

/**
 * Câmera do scanner: imagem ao vivo, um quadro pequeno em cinza por vez para o Dart achar a folha e a foto na
 * qualidade máxima. Os três em 4:3, para o contorno desenhado ao vivo valer na foto.
 */
class ScanCamera(private val activity: FlutterFragmentActivity, private val channel: MethodChannel) :
    PlatformView, MethodChannel.MethodCallHandler {
    // TextureView: a SurfaceView não acompanha recorte e animação das telas do Flutter.
    private val preview = PreviewView(activity).apply { implementationMode = PreviewView.ImplementationMode.COMPATIBLE }
    private val main = ContextCompat.getMainExecutor(activity)
    private val analysis = Executors.newSingleThreadExecutor()
    private val busy = AtomicBoolean(false)
    private var provider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var capture: ImageCapture? = null
    private var disposed = false

    init {
        channel.setMethodCallHandler(this)
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            if (disposed) return@addListener
            try {
                bind(future.get())
            } catch (e: Exception) {
                channel.invokeMethod("error", e.message ?: "$e")
            }
        }, main)
    }

    private fun bind(p: ProcessCameraProvider) {
        val rotation = @Suppress("DEPRECATION") activity.windowManager.defaultDisplay?.rotation ?: Surface.ROTATION_0
        val ratio = AspectRatioStrategy(AspectRatio.RATIO_4_3, AspectRatioStrategy.FALLBACK_RULE_AUTO)
        fun sizes(strategy: ResolutionStrategy) =
            ResolutionSelector.Builder().setAspectRatioStrategy(ratio).setResolutionStrategy(strategy).build()
        val small = ResolutionStrategy(
            android.util.Size(640, 480), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
        )
        val live = Preview.Builder()
            .setResolutionSelector(ResolutionSelector.Builder().setAspectRatioStrategy(ratio).build())
            .setTargetRotation(rotation).build()
        val frames = ImageAnalysis.Builder().setResolutionSelector(sizes(small)).setTargetRotation(rotation)
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
        val photo = ImageCapture.Builder().setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
            .setResolutionSelector(sizes(ResolutionStrategy.HIGHEST_AVAILABLE_STRATEGY))
            .setTargetRotation(rotation).setJpegQuality(95).build()
        live.surfaceProvider = preview.surfaceProvider
        frames.setAnalyzer(analysis, ::analyze)
        val selector =
            if (p.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) CameraSelector.DEFAULT_BACK_CAMERA
            else CameraSelector.DEFAULT_FRONT_CAMERA
        p.unbindAll()
        val cam = p.bindToLifecycle(activity, selector, live, frames, photo)
        provider = p
        camera = cam
        capture = photo
        channel.invokeMethod("ready", mapOf("torch" to cam.cameraInfo.hasFlashUnit()))
    }

    /** Manda um quadro reduzido e só manda outro quando o Dart terminar este. */
    private fun analyze(image: ImageProxy) {
        image.use {
            if (!busy.compareAndSet(false, true)) return
            val plane = it.planes[0]
            val step = (maxOf(it.width, it.height) / 320).coerceAtLeast(1)
            val w = it.width / step
            val h = it.height / step
            val out = ByteArray(w * h)
            val buf = plane.buffer
            for (y in 0 until h) for (x in 0 until w) {
                var sum = 0
                for (dy in 0 until step) for (dx in 0 until step) {
                    sum += buf.get((y * step + dy) * plane.rowStride + (x * step + dx) * plane.pixelStride).toInt() and 255
                }
                out[y * w + x] = (sum / (step * step)).toByte()
            }
            val frame = mapOf("y" to out, "w" to w, "h" to h, "turns" to it.imageInfo.rotationDegrees / 90)
            main.execute {
                if (disposed) return@execute
                channel.invokeMethod("frame", frame, object : MethodChannel.Result {
                    override fun success(result: Any?) = busy.set(false)
                    override fun error(code: String, message: String?, details: Any?) = busy.set(false)
                    override fun notImplemented() = busy.set(false)
                })
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "take" -> {
                val target = capture ?: return result.error("camera", "câmera fechada", null)
                val options = ImageCapture.OutputFileOptions.Builder(File(call.argument<String>("path")!!)).build()
                target.takePicture(options, main, object : ImageCapture.OnImageSavedCallback {
                    override fun onImageSaved(r: ImageCapture.OutputFileResults) = result.success(null)
                    override fun onError(e: ImageCaptureException) = result.error("camera", e.message, null)
                })
            }
            "torch" -> {
                camera?.cameraControl?.enableTorch(call.arguments as Boolean)
                result.success(null)
            }
            "focus" -> {
                val x = call.argument<Double>("x")!!.toFloat() * preview.width
                val y = call.argument<Double>("y")!!.toFloat() * preview.height
                val point = preview.meteringPointFactory.createPoint(x, y)
                camera?.cameraControl?.startFocusAndMetering(FocusMeteringAction.Builder(point).build())
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun getView(): View = preview

    override fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        provider?.unbindAll()
        analysis.shutdown()
    }
}
