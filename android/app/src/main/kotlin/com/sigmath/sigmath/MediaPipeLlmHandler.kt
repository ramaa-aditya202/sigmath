package com.sigmath.sigmath

import android.app.ActivityManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.genai.llminference.GraphOptions
import com.google.mediapipe.tasks.genai.llminference.LlmInference
import com.google.mediapipe.tasks.genai.llminference.LlmInferenceSession
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class MediaPipeLlmHandler(private val appContext: Context) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val cancelRequested = AtomicBoolean(false)

    @Volatile
    private var llmInference: LlmInference? = null

    @Volatile
    private var activeSession: LlmInferenceSession? = null

    @Volatile
    private var loadedModelPath: String? = null

    @Volatile
    private var loadedVisionEnabled: Boolean = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceMemoryInfo" -> handleDeviceMemoryInfo(result)
            "loadModel" -> handleLoadModel(call, result)
            "generateStoryboard" -> handleGenerateStoryboard(call, result)
            "unloadModel" -> handleUnloadModel(result)
            "cancelGeneration" -> handleCancelGeneration(result)
            else -> result.notImplemented()
        }
    }

    private fun handleDeviceMemoryInfo(result: MethodChannel.Result) {
        try {
            val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val memInfo = ActivityManager.MemoryInfo()
            am.getMemoryInfo(memInfo)

            val stat = StatFs(appContext.filesDir.absolutePath)
            val freeBytes = stat.availableBytes

            val totalMb = (memInfo.totalMem / (1024L * 1024L)).toInt()
            val availMb = (memInfo.availMem / (1024L * 1024L)).toInt()
            val freeStorageMb = (freeBytes / (1024L * 1024L)).toInt()

            result.success(
                mapOf(
                    "totalRamMb" to totalMb,
                    "availRamMb" to availMb,
                    "freeStorageMb" to freeStorageMb,
                    "lowMemory" to memInfo.lowMemory,
                    "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                ),
            )
        } catch (e: Exception) {
            result.error("DEVICE_INFO_ERROR", e.message, null)
        }
    }

    private fun handleLoadModel(call: MethodCall, result: MethodChannel.Result) {
        val modelPath = call.argument<String>("modelPath") ?: ""
        val maxTokens = call.argument<Int>("maxTokens") ?: 2048
        val enableVision = call.argument<Boolean>("enableVision") ?: true
        val useGpu = call.argument<Boolean>("useGpu") ?: true

        executor.execute {
            try {
                unloadSync()
                val file = File(modelPath)
                if (!file.exists() || file.length() <= 0L) {
                    postError(result, "MODEL_MISSING", "Model file not found at $modelPath")
                    return@execute
                }

                var backendUsed = if (useGpu) "GPU" else "CPU"
                var inference: LlmInference? = null

                if (useGpu) {
                    inference = tryCreateWithTokenFallback(
                        modelPath,
                        maxTokens,
                        enableVision,
                        LlmInference.Backend.GPU,
                    )
                    if (inference == null) {
                        backendUsed = "CPU"
                    }
                }

                if (inference == null) {
                    inference = tryCreateWithTokenFallback(
                        modelPath,
                        maxTokens,
                        enableVision,
                        LlmInference.Backend.CPU,
                    ) ?: createInference(modelPath, 2048, enableVision, LlmInference.Backend.CPU)
                }

                llmInference = inference
                loadedModelPath = modelPath
                loadedVisionEnabled = enableVision

                postSuccess(
                    result,
                    mapOf(
                        "loaded" to true,
                        "backend" to backendUsed,
                        "visionEnabled" to enableVision,
                    ),
                )
            } catch (t: Throwable) {
                unloadSync()
                postError(result, "MODEL_LOAD_ERROR", t.message ?: "Failed to load model")
            }
        }
    }

    private fun tryCreateWithTokenFallback(
        modelPath: String,
        preferredTokens: Int,
        enableVision: Boolean,
        backend: LlmInference.Backend,
    ): LlmInference? {
        val candidates = if (preferredTokens > 2048) listOf(preferredTokens, 2048) else listOf(preferredTokens)
        for (tokens in candidates) {
            try {
                return createInference(modelPath, tokens, enableVision, backend)
            } catch (_: Throwable) {}
        }
        return null
    }

    private fun createInference(
        modelPath: String,
        maxTokens: Int,
        enableVision: Boolean,
        backend: LlmInference.Backend,
    ): LlmInference {
        val builder = LlmInference.LlmInferenceOptions.builder()
            .setModelPath(modelPath)
            .setMaxTokens(maxTokens)
            .setPreferredBackend(backend)

        if (enableVision) {
            builder.setMaxNumImages(1)
        }
        return LlmInference.createFromOptions(appContext, builder.build())
    }

    private fun handleGenerateStoryboard(call: MethodCall, result: MethodChannel.Result) {
        val prompt = call.argument<String>("prompt") ?: ""
        val imageBytes = call.argument<ByteArray>("imageBytes")
        val temperature = (call.argument<Double>("temperature") ?: 0.2).toFloat()
        val topK = call.argument<Int>("topK") ?: 40

        cancelRequested.set(false)

        executor.execute {
            var session: LlmInferenceSession? = null
            try {
                val inference = llmInference
                if (inference == null) {
                    postError(result, "MODEL_NOT_LOADED", "LlmInference is not loaded")
                    return@execute
                }

                if (cancelRequested.get()) {
                    postError(result, "CANCELLED", "Inference cancelled")
                    return@execute
                }

                val useVision = imageBytes != null && imageBytes.isNotEmpty() && loadedVisionEnabled
                val sessionBuilder = LlmInferenceSession.LlmInferenceSessionOptions.builder()
                    .setTemperature(temperature)
                    .setTopK(topK)

                if (useVision) {
                    sessionBuilder.setGraphOptions(
                        GraphOptions.builder()
                            .setEnableVisionModality(true)
                            .build(),
                    )
                }

                session = LlmInferenceSession.createFromOptions(inference, sessionBuilder.build())
                activeSession = session

                session.addQueryChunk(prompt)

                if (useVision && imageBytes != null) {
                    val bmp = decodeScaledBitmap(imageBytes, 512)
                    if (bmp != null) {
                        val mpImage = BitmapImageBuilder(bmp).build()
                        session.addImage(mpImage)
                    }
                }

                if (cancelRequested.get()) {
                    postError(result, "CANCELLED", "Inference cancelled")
                    return@execute
                }

                val response = session.generateResponse() ?: ""
                if (cancelRequested.get()) {
                    postError(result, "CANCELLED", "Inference cancelled")
                    return@execute
                }

                postSuccess(result, response)
            } catch (t: Throwable) {
                if (cancelRequested.get()) {
                    postError(result, "CANCELLED", "Inference cancelled")
                } else {
                    postError(result, "INFERENCE_ERROR", t.message ?: "Generation failed")
                }
            } finally {
                activeSession = null
                try {
                    session?.close()
                } catch (_: Throwable) {}
            }
        }
    }

    private fun decodeScaledBitmap(bytes: ByteArray, maxEdge: Int): Bitmap? {
        val raw = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val maxDim = max(raw.width, raw.height)
        if (maxDim <= maxEdge) return raw
        val scale = maxEdge.toFloat() / maxDim.toFloat()
        val w = max(1, (raw.width * scale).roundToInt())
        val h = max(1, (raw.height * scale).roundToInt())
        val scaled = Bitmap.createScaledBitmap(raw, w, h, true)
        if (scaled != raw) raw.recycle()
        return scaled
    }

    private fun handleUnloadModel(result: MethodChannel.Result) {
        executor.execute {
            unloadSync()
            postSuccess(result, true)
        }
    }

    private fun handleCancelGeneration(result: MethodChannel.Result) {
        cancelRequested.set(true)
        try {
            activeSession?.cancelGenerateResponseAsync()
        } catch (_: Throwable) {}
        result.success(true)
    }

    fun unloadSync() {
        cancelRequested.set(true)
        try {
            activeSession?.close()
        } catch (_: Throwable) {}
        activeSession = null
        try {
            llmInference?.close()
        } catch (_: Throwable) {}
        llmInference = null
        loadedModelPath = null
        loadedVisionEnabled = false
    }

    private fun postSuccess(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post { result.error(code, message, null) }
    }
}
