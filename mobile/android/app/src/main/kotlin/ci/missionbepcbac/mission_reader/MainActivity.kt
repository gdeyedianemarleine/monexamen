package ci.missionbepcbac.mission_reader

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.URI
import java.net.URISyntaxException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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

        return try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(raw)).addCategory(Intent.CATEGORY_BROWSABLE))
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }
}
