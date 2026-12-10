package com.sigmath.sigmath

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.view.View
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.core.content.FileProvider
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class VideoExportHandler(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val cancelRequested = AtomicBoolean(false)

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startExport" -> handleStartExport(call, result)
            "cancelExport" -> {
                cancelRequested.set(true)
                result.success(true)
            }
            "shareVideo" -> handleShareOrOpen(call, result, isShare = true)
            "openVideo" -> handleShareOrOpen(call, result, isShare = false)
            else -> result.notImplemented()
        }
    }

    fun cancelSync() {
        cancelRequested.set(true)
    }

    private fun handleShareOrOpen(call: MethodCall, result: MethodChannel.Result, isShare: Boolean) {
        val filePath = call.argument<String>("filePath") ?: ""
        val title = call.argument<String>("title") ?: "Sigmath Video"
        val file = File(filePath)
        if (!file.exists()) {
            result.error("FILE_NOT_FOUND", "Video file not found: $filePath", null)
            return
        }
        try {
            val authority = "${activity.packageName}.fileprovider"
            val uri = FileProvider.getUriForFile(activity, authority, file)
            val intent = if (isShare) {
                Intent(Intent.ACTION_SEND).apply {
                    type = "video/mp4"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    putExtra(Intent.EXTRA_SUBJECT, title)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            } else {
                Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "video/mp4")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            }
            val chooser = if (isShare) Intent.createChooser(intent, title) else intent
            activity.startActivity(chooser)
            result.success(true)
        } catch (e: Exception) {
            result.error("INTENT_ERROR", e.message, null)
        }
    }

    private fun handleStartExport(call: MethodCall, result: MethodChannel.Result) {
        val stageUrl = call.argument<String>("stageUrl") ?: ""
        val storyboardJson = call.argument<String>("storyboardJson") ?: "{}"
        val sceneDurationsRaw = call.argument<List<Double>>("sceneDurationsSec") ?: emptyList()
        val audioWavPaths = call.argument<List<String?>>("audioWavPaths") ?: emptyList()
        val reqWidth = call.argument<Int>("width") ?: 1280
        val reqHeight = call.argument<Int>("height") ?: 720
        val fps = (call.argument<Int>("fps") ?: 24).coerceIn(12, 60)
        val outputPath = call.argument<String>("outputPath") ?: ""
        val title = call.argument<String>("title") ?: "sigmath_video"

        // H.264 requires even width/height
        val width = reqWidth - (reqWidth % 2)
        val height = reqHeight - (reqHeight % 2)

        cancelRequested.set(false)

        executor.execute {
            val outFile = File(outputPath)
            outFile.parentFile?.mkdirs()
            val videoTmp = File(outFile.parentFile, "tmp_video_${System.currentTimeMillis()}.mp4")
            val audioTmp = File(outFile.parentFile, "tmp_audio_${System.currentTimeMillis()}.m4a")

            var offscreenWebView: WebView? = null
            var bitmap: Bitmap? = null

            try {
                if (stageUrl.isEmpty() || outputPath.isEmpty()) {
                    postError(result, "INVALID_ARGS", "Missing stageUrl or outputPath")
                    return@execute
                }

                val durations = if (sceneDurationsRaw.isEmpty()) listOf(4.0) else sceneDurationsRaw
                val totalDurationSec = durations.sum().coerceAtLeast(1.0)
                val totalFrames = max(1, (totalDurationSec * fps).roundToInt())

                emitProgress("rendering", 0.03, 0, totalFrames)

                // 1. Create & prepare offscreen WebView on main thread
                offscreenWebView = createAndLoadWebView(
                    stageUrl = stageUrl,
                    storyboardJson = storyboardJson,
                    durations = durations,
                    width = width,
                    height = height,
                )

                checkCancelled()

                // 2. Encode deterministic WebView frames to videoTmp via MediaCodec Surface
                bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                encodeWebViewFramesToMp4(
                    webView = offscreenWebView,
                    bitmap = bitmap,
                    videoTmp = videoTmp,
                    width = width,
                    height = height,
                    fps = fps,
                    totalFrames = totalFrames,
                )

                // Release WebView + bitmap ASAP before audio encoding
                destroyWebViewSync(offscreenWebView)
                offscreenWebView = null
                bitmap.recycle()
                bitmap = null

                checkCancelled()

                // 3. Encode synchronized WAV audio tracks -> AAC .m4a (if any scene has audio)
                val hasAudio = audioWavPaths.any { p -> !p.isNullOrBlank() && File(p).exists() }
                var audioReady = false
                if (hasAudio) {
                    emitProgress("audio", 0.85, totalFrames, totalFrames)
                    audioReady = encodeSceneWavsToAac(
                        wavPaths = audioWavPaths,
                        sceneDurations = durations,
                        audioTmp = audioTmp,
                    )
                }

                checkCancelled()

                // 4. Mux videoTmp (+ audioTmp) into final outputPath
                emitProgress("muxing", 0.93, totalFrames, totalFrames)
                if (audioReady && audioTmp.exists() && audioTmp.length() > 0) {
                    remuxVideoAndAudio(videoTmp, audioTmp, outFile)
                } else {
                    if (outFile.exists()) outFile.delete()
                    if (!videoTmp.renameTo(outFile)) {
                        videoTmp.copyTo(outFile, overwrite = true)
                    }
                }

                // 5. Publish a copy to Movies/Sigmath via MediaStore
                val galleryUri = publishToMediaStore(outFile, title)
                emitProgress("done", 1.0, totalFrames, totalFrames)

                postSuccess(
                    result,
                    mapOf(
                        "filePath" to outFile.absolutePath,
                        "galleryUri" to galleryUri,
                        "resolution" to "${width}x$height • ${fps}fps",
                        "durationSec" to totalDurationSec,
                        "fileSizeBytes" to outFile.length(),
                    ),
                )
            } catch (_: InterruptedException) {
                if (outFile.exists()) outFile.delete()
                postError(result, "CANCELLED", "Export cancelled")
            } catch (t: Throwable) {
                if (outFile.exists()) outFile.delete()
                val code = if (cancelRequested.get()) "CANCELLED" else "EXPORT_ERROR"
                postError(result, code, t.message ?: "Video export failed")
            } finally {
                destroyWebViewSync(offscreenWebView)
                bitmap?.recycle()
                if (videoTmp.exists()) videoTmp.delete()
                if (audioTmp.exists()) audioTmp.delete()
            }
        }
    }

    private fun checkCancelled() {
        if (cancelRequested.get()) {
            throw InterruptedException("Export cancelled")
        }
    }

    private fun createAndLoadWebView(
        stageUrl: String,
        storyboardJson: String,
        durations: List<Double>,
        width: Int,
        height: Int,
    ): WebView {
        val readyLatch = CountDownLatch(1)
        var createdView: WebView? = null

        val createLatch = CountDownLatch(1)
        mainHandler.post {
            val wv = WebView(activity.applicationContext).apply {
                setLayerType(View.LAYER_TYPE_SOFTWARE, null)
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.useWideViewPort = true
                settings.loadWithOverviewMode = true
                webViewClient = object : WebViewClient() {
                    override fun onPageFinished(view: WebView?, url: String?) {
                        readyLatch.countDown()
                    }
                }
            }
            val wSpec = View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY)
            val hSpec = View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY)
            wv.measure(wSpec, hSpec)
            wv.layout(0, 0, width, height)
            wv.loadUrl(stageUrl)
            createdView = wv
            createLatch.countDown()
        }

        createLatch.await(10, TimeUnit.SECONDS)
        readyLatch.await(15, TimeUnit.SECONDS)

        val wv = createdView ?: throw IllegalStateException("Failed to create offscreen WebView")

        // Inject storyboard & enable export mode
        val durJson = durations.joinToString(prefix = "[", postfix = "]")
        val injectLatch = CountDownLatch(1)
        mainHandler.post {
            val js = """
                (function() {
                  if (window.SigmathEngine) {
                    window.SigmathEngine.setExportMode(true);
                    window.SigmathEngine.loadStoryboard($storyboardJson, $durJson);
                  }
                })();
            """.trimIndent()
            wv.evaluateJavascript(js) {
                mainHandler.postDelayed({ injectLatch.countDown() }, 220)
            }
        }
        injectLatch.await(10, TimeUnit.SECONDS)
        return wv
    }

    private fun destroyWebViewSync(wv: WebView?) {
        if (wv == null) return
        val latch = CountDownLatch(1)
        mainHandler.post {
            try {
                wv.stopLoading()
                wv.destroy()
            } catch (_: Throwable) {}
            latch.countDown()
        }
        latch.await(3, TimeUnit.SECONDS)
    }

    private fun encodeWebViewFramesToMp4(
        webView: WebView,
        bitmap: Bitmap,
        videoTmp: File,
        width: Int,
        height: Int,
        fps: Int,
        totalFrames: Int,
    ) {
        val bitRate = if (width * height >= 1920 * 1080) 7_000_000 else 4_000_000
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitRate)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }

        val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val inputSurface = encoder.createInputSurface()
        encoder.start()

        val muxer = MediaMuxer(videoTmp.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        var encodedFrames = 0L
        val bufferInfo = MediaCodec.BufferInfo()
        val bitmapCanvas = Canvas(bitmap)

        fun drainEncoder(endOfStream: Boolean) {
            if (endOfStream) {
                encoder.signalEndOfInputStream()
            }
            while (true) {
                val outIndex = encoder.dequeueOutputBuffer(bufferInfo, 10_000)
                if (outIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
                    if (!endOfStream) break
                } else if (outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    if (muxerStarted) throw RuntimeException("Format changed twice")
                    trackIndex = muxer.addTrack(encoder.outputFormat)
                    muxer.start()
                    muxerStarted = true
                } else if (outIndex >= 0) {
                    val encodedData = encoder.getOutputBuffer(outIndex)
                        ?: throw RuntimeException("Null encoder buffer $outIndex")
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                        bufferInfo.size = 0
                    }
                    if (bufferInfo.size > 0 && muxerStarted) {
                        encodedData.position(bufferInfo.offset)
                        encodedData.limit(bufferInfo.offset + bufferInfo.size)
                        bufferInfo.presentationTimeUs = (encodedFrames * 1_000_000L) / fps
                        muxer.writeSampleData(trackIndex, encodedData, bufferInfo)
                        encodedFrames++
                    }
                    encoder.releaseOutputBuffer(outIndex, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        break
                    }
                }
            }
        }

        try {
            for (i in 0 until totalFrames) {
                checkCancelled()
                val tSec = i.toDouble() / fps.toDouble()

                val frameLatch = CountDownLatch(1)
                mainHandler.post {
                    webView.evaluateJavascript("window.SigmathEngine && window.SigmathEngine.seekTime($tSec);") {
                        mainHandler.postDelayed({
                            bitmap.eraseColor(android.graphics.Color.parseColor("#0E0E12"))
                            webView.draw(bitmapCanvas)
                            frameLatch.countDown()
                        }, 24)
                    }
                }
                frameLatch.await(5, TimeUnit.SECONDS)

                val surfaceCanvas = inputSurface.lockCanvas(null)
                try {
                    surfaceCanvas.drawBitmap(bitmap, 0f, 0f, null)
                } finally {
                    inputSurface.unlockCanvasAndPost(surfaceCanvas)
                }

                drainEncoder(false)

                val pct = 0.05 + (0.77 * ((i + 1).toDouble() / totalFrames.toDouble()))
                emitProgress("rendering", pct, i + 1, totalFrames)
            }

            drainEncoder(true)
        } finally {
            try {
                encoder.stop()
            } catch (_: Throwable) {}
            try {
                encoder.release()
            } catch (_: Throwable) {}
            try {
                inputSurface.release()
            } catch (_: Throwable) {}
            if (muxerStarted) {
                try {
                    muxer.stop()
                } catch (_: Throwable) {}
            }
            try {
                muxer.release()
            } catch (_: Throwable) {}
        }
    }

    private fun encodeSceneWavsToAac(
        wavPaths: List<String?>,
        sceneDurations: List<Double>,
        audioTmp: File,
    ): Boolean {
        val targetRate = 44100
        val pcmSamples = ArrayList<Short>()

        for (idx in sceneDurations.indices) {
            val dur = sceneDurations[idx]
            val targetCount = max(1, (dur * targetRate).roundToInt())
            val wavPath = wavPaths.getOrNull(idx)
            val sceneSamples = if (!wavPath.isNullOrBlank() && File(wavPath).exists()) {
                readWavAsMono44k(File(wavPath), targetRate)
            } else {
                ShortArray(0)
            }

            val copyCount = min(targetCount, sceneSamples.size)
            for (j in 0 until copyCount) {
                pcmSamples.add(sceneSamples[j])
            }
            for (j in copyCount until targetCount) {
                pcmSamples.add(0)
            }
        }

        if (pcmSamples.isEmpty()) return false

        val pcmBytes = ByteArray(pcmSamples.size * 2)
        val bb = ByteBuffer.wrap(pcmBytes).order(ByteOrder.LITTLE_ENDIAN)
        for (s in pcmSamples) bb.putShort(s)

        val audioFormat = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, targetRate, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 96_000)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
        }

        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        codec.configure(audioFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()

        val muxer = MediaMuxer(audioTmp.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var audioTrack = -1
        var muxerStarted = false
        val info = MediaCodec.BufferInfo()

        try {
            var offset = 0
            var inputDone = false
            var outputDone = false
            var samplesFed = 0L

            while (!outputDone) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = codec.getInputBuffer(inIdx)!!
                        inBuf.clear()
                        if (offset >= pcmBytes.size) {
                            codec.queueInputBuffer(
                                inIdx,
                                0,
                                0,
                                (samplesFed * 1_000_000L) / targetRate,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                            inputDone = true
                        } else {
                            val chunkSize = min(inBuf.remaining(), pcmBytes.size - offset)
                            inBuf.put(pcmBytes, offset, chunkSize)
                            val ptsUs = (samplesFed * 1_000_000L) / targetRate
                            codec.queueInputBuffer(inIdx, 0, chunkSize, ptsUs, 0)
                            offset += chunkSize
                            samplesFed += chunkSize / 2
                        }
                    }
                }

                val outIdx = codec.dequeueOutputBuffer(info, 10_000)
                if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    audioTrack = muxer.addTrack(codec.outputFormat)
                    muxer.start()
                    muxerStarted = true
                } else if (outIdx >= 0) {
                    val outBuf = codec.getOutputBuffer(outIdx)!!
                    if ((info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                        info.size = 0
                    }
                    if (info.size > 0 && muxerStarted) {
                        outBuf.position(info.offset)
                        outBuf.limit(info.offset + info.size)
                        muxer.writeSampleData(audioTrack, outBuf, info)
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }
            return muxerStarted
        } finally {
            try { codec.stop() } catch (_: Throwable) {}
            try { codec.release() } catch (_: Throwable) {}
            if (muxerStarted) {
                try { muxer.stop() } catch (_: Throwable) {}
            }
            try { muxer.release() } catch (_: Throwable) {}
        }
    }

    private fun readWavAsMono44k(file: File, targetRate: Int): ShortArray {
        val bytes = file.readBytes()
        if (bytes.size < 44) return ShortArray(0)
        val bb = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)

        val channels = bb.getShort(22).toInt().coerceAtLeast(1)
        val sampleRate = bb.getInt(24).coerceAtLeast(8000)
        val bitsPerSample = bb.getShort(34).toInt().coerceAtLeast(16)
        if (bitsPerSample != 16) return ShortArray(0)

        var pos = 12
        var dataOffset = 44
        var dataLen = bytes.size - 44
        while (pos + 8 <= bytes.size) {
            val id = String(bytes, pos, 4)
            val sz = bb.getInt(pos + 4)
            if (id == "data") {
                dataOffset = pos + 8
                dataLen = min(sz, bytes.size - dataOffset)
                break
            }
            pos += 8 + max(0, sz)
        }

        val frameBytes = 2 * channels
        val frameCount = dataLen / frameBytes
        if (frameCount <= 0) return ShortArray(0)

        val mono = ShortArray(frameCount)
        for (i in 0 until frameCount) {
            var sum = 0
            val base = dataOffset + i * frameBytes
            for (c in 0 until channels) {
                sum += bb.getShort(base + c * 2).toInt()
            }
            mono[i] = (sum / channels).toShort()
        }

        if (sampleRate == targetRate) return mono

        val outCount = max(1, ((mono.size.toLong() * targetRate) / sampleRate).toInt())
        val resampled = ShortArray(outCount)
        val ratio = (mono.size - 1).toDouble() / max(1, outCount - 1).toDouble()
        for (i in 0 until outCount) {
            val srcPos = i * ratio
            val idx0 = srcPos.toInt().coerceIn(0, mono.size - 1)
            val idx1 = min(idx0 + 1, mono.size - 1)
            val frac = srcPos - idx0
            val sample = mono[idx0] * (1.0 - frac) + mono[idx1] * frac
            resampled[i] = sample.roundToInt().toShort()
        }
        return resampled
    }

    private fun remuxVideoAndAudio(videoFile: File, audioFile: File, outFile: File) {
        if (outFile.exists()) outFile.delete()
        val videoEx = MediaExtractor()
        val audioEx = MediaExtractor()
        val muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

        try {
            videoEx.setDataSource(videoFile.absolutePath)
            var vSrcTrack = -1
            for (i in 0 until videoEx.trackCount) {
                val fmt = videoEx.getTrackFormat(i)
                if (fmt.getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true) {
                    vSrcTrack = i
                    break
                }
            }
            videoEx.selectTrack(vSrcTrack)
            val vDstTrack = muxer.addTrack(videoEx.getTrackFormat(vSrcTrack))

            audioEx.setDataSource(audioFile.absolutePath)
            var aSrcTrack = -1
            for (i in 0 until audioEx.trackCount) {
                val fmt = audioEx.getTrackFormat(i)
                if (fmt.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                    aSrcTrack = i
                    break
                }
            }
            val aDstTrack = if (aSrcTrack >= 0) {
                audioEx.selectTrack(aSrcTrack)
                muxer.addTrack(audioEx.getTrackFormat(aSrcTrack))
            } else {
                -1
            }

            muxer.start()
            val buf = ByteBuffer.allocate(512 * 1024)
            val info = MediaCodec.BufferInfo()

            while (true) {
                val sz = videoEx.readSampleData(buf, 0)
                if (sz < 0) break
                info.set(0, sz, videoEx.sampleTime, videoEx.sampleFlags)
                muxer.writeSampleData(vDstTrack, buf, info)
                videoEx.advance()
            }

            if (aDstTrack >= 0) {
                while (true) {
                    val sz = audioEx.readSampleData(buf, 0)
                    if (sz < 0) break
                    info.set(0, sz, audioEx.sampleTime, audioEx.sampleFlags)
                    muxer.writeSampleData(aDstTrack, buf, info)
                    audioEx.advance()
                }
            }
            muxer.stop()
        } finally {
            try { videoEx.release() } catch (_: Throwable) {}
            try { audioEx.release() } catch (_: Throwable) {}
            try { muxer.release() } catch (_: Throwable) {}
        }
    }

    private fun publishToMediaStore(mp4File: File, title: String): String? {
        return try {
            val safeName = title.replace(Regex("[^A-Za-z0-9_\\-]"), "_").take(40)
            val displayName = "${safeName}_${System.currentTimeMillis()}.mp4"
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, displayName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/Sigmath")
                    put(MediaStore.Video.Media.IS_PENDING, 1)
                }
            }
            val resolver = activity.contentResolver
            val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values) ?: return null
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(mp4File).use { input ->
                    input.copyTo(out)
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.Video.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            }
            uri.toString()
        } catch (_: Throwable) {
            null
        }
    }

    private fun emitProgress(stage: String, progress: Double, currentFrame: Int, totalFrames: Int) {
        mainHandler.post {
            eventSink?.success(
                mapOf(
                    "stage" to stage,
                    "progress" to progress,
                    "currentFrame" to currentFrame,
                    "totalFrames" to totalFrames,
                ),
            )
        }
    }

    private fun postSuccess(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post { result.error(code, message, null) }
    }
}
