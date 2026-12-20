package ci.missionbepcbac.mission_reader

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.URI
import java.net.URISyntaxException

class MainActivity : FlutterActivity() {
    private var bankChannel: MethodChannel? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        bankChannel?.let { BankSync.detach(it) }
        bankChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (packageName == BankSync.PACKAGE) {
            val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mission/bank")
            bankChannel = channel
            BankSync.attach(applicationContext, channel)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ci.missionbepcbac/summary")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> speakSummary(call.arguments as? String, result)
                    "stop" -> {
                        finishReading(true)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ci.missionbepcbac/documents")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    result.success(openDocument(call.arguments as? String))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun openDocument(raw: String?): Boolean {
        if (raw == null) return false
        if (raw in setOf(
            "https://monexamen.vercel.app/media/tir.mp4",
            "https://monexamen.vercel.app/media/tangente.mp4",
            "https://monexamen.vercel.app/media/proportion.mp4"
        )) return openBrowser(raw)
        val url = try {
            URI(raw)
        } catch (_: URISyntaxException) {
            return false
        }
        val hosts = setOf("dpfc-ci.net", "ecole-ci.org", "fomesoutra.com", "www.fomesoutra.com")
        if (url.scheme != "https" || url.rawAuthority !in hosts || url.rawQuery != null) return false
        if (url.rawFragment?.matches(Regex("page=[1-9][0-9]*")) == false) return false
        val path = url.rawPath?.lowercase() ?: return false
        if (listOf(".pdf", ".doc", ".docx", "/file").none { path.endsWith(it) }) return false

        return openBrowser(raw)
    }

    private fun openBrowser(raw: String): Boolean {
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(raw)).addCategory(Intent.CATEGORY_BROWSABLE))
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private var reader: TextToSpeech? = null
    private var request: MethodChannel.Result? = null
    private val initTimeout = Runnable { finishReading(false) }

    private fun finishReading(ok: Boolean) {
        main.removeCallbacks(initTimeout)
        val previous = request
        request = null
        val engine = reader
        reader = null
        try {
            engine?.stop()
        } catch (_: RuntimeException) {
            // The system engine may already be disconnected.
        }
        try {
            engine?.shutdown()
        } catch (_: RuntimeException) {
            // Still complete the outstanding Flutter request.
        }
        previous?.success(ok)
    }

    private fun speakSummary(text: String?, result: MethodChannel.Result) {
        finishReading(true)
        if (text.isNullOrBlank() || text.length > TextToSpeech.getMaxSpeechInputLength()) {
            result.success(false)
            return
        }
        request = result
        main.postDelayed(initTimeout, 10000)
        try {
            reader = TextToSpeech(applicationContext) { status ->
                // Always defer: onInit can fire before the constructor returns.
                main.post {
                    if (request !== result) return@post
                    main.removeCallbacks(initTimeout)
                    val engine = reader
                    if (status != TextToSpeech.SUCCESS || engine == null) {
                        finishReading(false)
                        return@post
                    }
                    try {
                        val voice = engine.voices?.firstOrNull {
                            it.locale.language == "fr" && !it.isNetworkConnectionRequired &&
                                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
                        }
                        if (voice == null || engine.setVoice(voice) != TextToSpeech.SUCCESS ||
                            engine.voice?.name != voice.name || engine.voice?.isNetworkConnectionRequired != false) {
                            finishReading(false)
                            return@post
                        }
                        val listener = object : UtteranceProgressListener() {
                            private fun complete(ok: Boolean) {
                                main.post { if (request === result) finishReading(ok) }
                            }
                            override fun onStart(id: String?) {}
                            override fun onDone(id: String?) = complete(true)
                            @Deprecated("Callback for older speech engines")
                            override fun onError(id: String?) = complete(false)
                            override fun onError(id: String?, code: Int) = complete(false)
                        }
                        if (engine.setOnUtteranceProgressListener(listener) != TextToSpeech.SUCCESS ||
                            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "summary") != TextToSpeech.SUCCESS) {
                            finishReading(false)
                        }
                    } catch (_: RuntimeException) {
                        finishReading(false)
                    }
                }
            }
        } catch (_: RuntimeException) {
            finishReading(false)
        }
    }

    override fun onStop() {
        finishReading(true)
        super.onStop()
    }

    override fun onDestroy() {
        finishReading(true)
        super.onDestroy()
    }
}
