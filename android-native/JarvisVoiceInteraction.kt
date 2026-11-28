package com.jarvis.jarvis_omega

import android.os.Bundle
import android.view.View
import android.widget.FrameLayout
import android.service.voice.VoiceInteractionService
import android.service.voice.VoiceInteractionSession
import android.service.voice.VoiceInteractionSessionService
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

class JarvisVoiceInteractionService : VoiceInteractionService()

class JarvisVoiceInteractionSessionService : VoiceInteractionSessionService() {
    override fun onNewSession(args: Bundle): VoiceInteractionSession = JarvisVoiceInteractionSession(this)
}

private class JarvisVoiceInteractionSession(context: android.content.Context) : VoiceInteractionSession(context) {
    private var engine: FlutterEngine? = null
    private var flutterView: FlutterView? = null

    override fun onShow(args: Bundle?, showFlags: Int) {
        super.onShow(args, showFlags)
        showWindow()
    }

    override fun onCreateContentView(): View {
        val root = FrameLayout(context)
        val flutterEngine = FlutterEngine(context.applicationContext)
        engine = flutterEngine
        flutterEngine.navigationChannel.setInitialRoute("/assistant")
        GeneratedPluginRegistrant.registerWith(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.jarvis/assistant")
            .setMethodCallHandler { call, result ->
                if (call.method == "dismiss") {
                    hide()
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
        flutterEngine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        val view = FlutterView(context)
        flutterView = view
        view.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        view.attachToFlutterEngine(flutterEngine)
        root.addView(view, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        return root
    }

    override fun onDestroy() {
        flutterView?.detachFromFlutterEngine()
        flutterView = null
        engine?.destroy()
        engine = null
        super.onDestroy()
    }
}
