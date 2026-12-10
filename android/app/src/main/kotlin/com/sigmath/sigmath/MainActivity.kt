package com.sigmath.sigmath

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var mediaPipeHandler: MediaPipeLlmHandler? = null
    private var videoExportHandler: VideoExportHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val mpHandler = MediaPipeLlmHandler(applicationContext)
        mediaPipeHandler = mpHandler
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sigmath/mediapipe_llm",
        ).setMethodCallHandler(mpHandler)

        val vxHandler = VideoExportHandler(this)
        videoExportHandler = vxHandler
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sigmath/video_exporter",
        ).setMethodCallHandler(vxHandler)
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sigmath/video_exporter_progress",
        ).setStreamHandler(vxHandler)
    }

    override fun onDestroy() {
        mediaPipeHandler?.unloadSync()
        mediaPipeHandler = null
        videoExportHandler?.cancelSync()
        videoExportHandler = null
        super.onDestroy()
    }
}
