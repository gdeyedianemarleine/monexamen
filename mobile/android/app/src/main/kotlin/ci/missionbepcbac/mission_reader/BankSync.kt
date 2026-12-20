package ci.missionbepcbac.mission_reader

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.system.Os
import android.util.JsonReader
import android.util.JsonToken
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStream
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.HttpsURLConnection
import org.json.JSONObject

/** The scheduler persists the network constraint across restarts. */
class BankSyncJob : JobService() {
    private val running = mutableMapOf<Int, Future<*>>()

    override fun onStartJob(params: JobParameters): Boolean {
        if (packageName != BankSync.PACKAGE) return false
        val id = params.jobId
        val app = applicationContext
        lateinit var task: Future<*>
        task = BankSync.worker.submit {
            val ok = BankSync.update(app)
            BankSync.main.post {
                if (running[id] === task) {
                    running.remove(id)
                    jobFinished(params, !ok)
                }
            }
        }
        running[id] = task
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        running.remove(params.jobId)?.cancel(true)
        return true
    }
}

internal object BankSync {
    const val PACKAGE = "ci.missionbepcbac.banque"
    private const val BASE = "https://raw.githubusercontent.com/gdeyedianemarleine/monexamen/main/offline/"
    private const val LIMIT = 24 * 1024 * 1024
    private const val PERIODIC = 22701
    private const val START = 22702
    private const val CACHE = "mission-bank.json"
    private val digestPattern = Regex("[a-f0-9]{64}")
    private val requested = AtomicBoolean()
    val worker = Executors.newSingleThreadExecutor()
    private val reader = Executors.newSingleThreadExecutor()
    val main = Handler(Looper.getMainLooper())
    private var current: MethodChannel? = null

    fun attach(app: Context, channel: MethodChannel) {
        current = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> reader.execute {
                    // MethodChannel.Result is thread-safe. Encoding a large string
                    // on the UI thread would block scrolling during a refresh.
                    val file = File(app.filesDir, CACHE)
                    val data = try {
                        if (file.length() in 1L..LIMIT.toLong()) file.readText() else null
                    } catch (_: Exception) { null }
                    result.success(data)
                }
                "refresh" -> {
                    refresh(app)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        val scheduled = try {
            val scheduler = app.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            val component = ComponentName(app, BankSyncJob::class.java)
            fun job(id: Int) = JobInfo.Builder(id, component)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
            if (scheduler.getPendingJob(PERIODIC) == null) {
                scheduler.schedule(job(PERIODIC).setPeriodic(TimeUnit.HOURS.toMillis(6)).build())
            }
            scheduler.getPendingJob(START) != null ||
                scheduler.schedule(job(START).build()) == JobScheduler.RESULT_SUCCESS
        } catch (_: RuntimeException) { false }
        if (!scheduled) refresh(app)
    }

    fun detach(channel: MethodChannel) {
        channel.setMethodCallHandler(null)
        if (current === channel) current = null
    }

    private fun refresh(app: Context) {
        if (!requested.compareAndSet(false, true)) return
        worker.execute {
            try { update(app) } finally { requested.set(false) }
        }
    }

    /** Never accept redirects, credentials, or URLs from the feed. */
    private fun transfer(name: String, maximum: Int, out: OutputStream): Int {
        val connection = URL(BASE + name).openConnection() as HttpsURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.connectTimeout = 12000
            connection.readTimeout = 25000
            connection.setRequestProperty("Accept-Encoding", "identity")
            check(connection.responseCode == 200 && connection.contentLength <= maximum)
            var total = 0
            connection.inputStream.use { input ->
                val buffer = ByteArray(32768)
                while (true) {
                    check(!Thread.currentThread().isInterrupted)
                    val n = input.read(buffer)
                    if (n == -1) break
                    total += n
                    check(total <= maximum)
                    out.write(buffer, 0, n)
                }
            }
            return total
        } finally {
            connection.disconnect()
        }
    }

    private fun digest(file: File): String {
        val sha = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(32768)
            while (true) {
                val n = input.read(buffer)
                if (n == -1) break
                sha.update(buffer, 0, n)
            }
        }
        return sha.digest().joinToString("") { "%02x".format(it) }
    }

    private fun verifyJson(file: File) {
        val decoder = Charsets.UTF_8.newDecoder()
        JsonReader(java.io.InputStreamReader(file.inputStream(), decoder)).use { json ->
            fun array(nonEmpty: Boolean) {
                json.beginArray()
                if (nonEmpty) check(json.hasNext())
                while (json.hasNext()) {
                    if (nonEmpty) check(json.peek() == JsonToken.BEGIN_OBJECT)
                    json.skipValue()
                }
                json.endArray()
            }
            val seen = mutableSetOf<String>()
            json.beginObject()
            while (json.hasNext()) {
                val key = json.nextName()
                check(seen.add(key))
                when (key) {
                    "version" -> check(json.peek() == JsonToken.NUMBER && json.nextInt() == 1)
                    "sources", "removed" -> array(false)
                    "lessons" -> array(true)
                    "workshops" -> {
                        json.beginObject()
                        var lessons = false
                        while (json.hasNext()) {
                            if (json.nextName() == "lessons") {
                                check(!lessons)
                                array(true)
                                lessons = true
                            } else json.skipValue()
                        }
                        check(lessons)
                        json.endObject()
                    }
                    else -> json.skipValue()
                }
            }
            json.endObject()
            check(seen.containsAll(listOf("version", "workshops", "lessons", "sources", "removed")))
            check(json.peek() == JsonToken.END_DOCUMENT)
        }
    }

    /** Only the serial worker writes. Readers can keep the old inode during rename. */
    fun update(app: Context): Boolean {
        return try {
            val buffer = ByteArrayOutputStream()
            transfer("bank-feed.json", 4096, buffer)
            val index = JSONObject(buffer.toString("UTF-8"))
            check(index.get("version") == 1)
            val sha = index.getString("sha256")
            val size = index.get("size") as Int
            check(digestPattern.matches(sha) && size in 1..LIMIT)
            val cached = File(app.filesDir, CACHE)
            if (cached.length() == size.toLong() && digest(cached) == sha) return true
            val staging = File(app.filesDir, "$CACHE.pending")
            try {
                FileOutputStream(staging).use { output ->
                    check(transfer("$sha.json", size, output) == size)
                    output.fd.sync()
                }
                check(digest(staging) == sha)
                verifyJson(staging)
                check(!Thread.currentThread().isInterrupted)
                Os.rename(staging.path, cached.path)
                main.post { current?.invokeMethod("changed", null) }
                true
            } finally {
                staging.delete()
            }
        } catch (_: Exception) {
            false
        }
    }
}
