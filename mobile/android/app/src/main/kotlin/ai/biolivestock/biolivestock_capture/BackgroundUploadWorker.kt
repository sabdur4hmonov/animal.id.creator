package ai.biolivestock.biolivestock_capture

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

object BackgroundUploads {
    const val CHANNEL = "ai.biolivestock/background_sync"
    private const val PERIODIC = "chorvam-field-sync-periodic"
    private const val ONCE = "chorvam-field-sync-once"
    private var activeOwner: Any? = null

    fun isDemo(context: Context) = context.packageName.split('.').contains("demo")
    fun prefs(context: Context) = context.getSharedPreferences("chorvam_sync", Context.MODE_PRIVATE)

    @Synchronized fun acquire(owner: Any): Boolean {
        if (activeOwner != null) return false
        activeOwner = owner
        return true
    }

    @Synchronized fun release(owner: Any) {
        if (activeOwner === owner) activeOwner = null
    }

    fun connected(context: Context, wifiOnly: Boolean): Boolean {
        val network = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val capabilities = network.getNetworkCapabilities(network.activeNetwork) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            (!wifiOnly || capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI))
    }

    fun configure(context: Context, enabled: Boolean, wifiOnly: Boolean) {
        if (isDemo(context)) return
        check(prefs(context).edit().putBoolean("enabled", enabled).putBoolean("wifiOnly", wifiOnly).commit())
        val manager = WorkManager.getInstance(context)
        if (!enabled) {
            manager.cancelUniqueWork(PERIODIC)
            manager.cancelUniqueWork(ONCE)
            return
        }
        val constraints = Constraints.Builder().setRequiredNetworkType(
            if (wifiOnly) NetworkType.UNMETERED else NetworkType.CONNECTED,
        ).setRequiresBatteryNotLow(true).build()
        val periodic = PeriodicWorkRequestBuilder<BackgroundUploadWorker>(30, TimeUnit.MINUTES)
            .setConstraints(constraints).setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 2, TimeUnit.MINUTES).build()
        val immediate = OneTimeWorkRequestBuilder<BackgroundUploadWorker>()
            .setConstraints(constraints).setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 2, TimeUnit.MINUTES).build()
        manager.enqueueUniquePeriodicWork(PERIODIC, ExistingPeriodicWorkPolicy.UPDATE, periodic)
        manager.enqueueUniqueWork(ONCE, ExistingWorkPolicy.REPLACE, immediate)
    }

    fun attach(context: Context, engine: FlutterEngine, owner: Any) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, reply ->
            val settings = prefs(context)
            when (call.method) {
                "acquire" -> reply.success(!isDemo(context) && acquire(owner))
                "release" -> { release(owner); reply.success(null) }
                "settings" -> reply.success(mapOf(
                    "available" to !isDemo(context), "enabled" to settings.getBoolean("enabled", false),
                    "wifiOnly" to settings.getBoolean("wifiOnly", true),
                    "lastRun" to settings.getLong("lastRun", 0), "errors" to settings.getInt("errors", 0),
                ))
                "configure" -> {
                    try {
                        configure(context, call.argument<Boolean>("enabled") == true, call.argument<Boolean>("wifiOnly") != false)
                        reply.success(null)
                    } catch (problem: Exception) {
                        reply.error("schedule_failed", problem.javaClass.simpleName, null)
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }
}

class BackgroundUploadWorker(context: Context, parameters: WorkerParameters) : Worker(context, parameters) {
    private val handler = Handler(Looper.getMainLooper())
    private val done = CountDownLatch(1)
    private val stopped = AtomicBoolean(false)
    private val result = AtomicReference<Result>(Result.retry())
    private var engine: FlutterEngine? = null

    override fun doWork(): Result {
        val context = applicationContext
        val settings = BackgroundUploads.prefs(context)
        if (BackgroundUploads.isDemo(context) || !settings.getBoolean("enabled", false)) return Result.success()
        if (!BackgroundUploads.connected(context, settings.getBoolean("wifiOnly", true))) return Result.retry()
        if (!BackgroundUploads.acquire(this)) return Result.retry()
        if (stopped.get()) {
            BackgroundUploads.release(this)
            return Result.retry()
        }
        handler.post {
            if (stopped.get()) return@post
            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(context)
                loader.ensureInitializationComplete(context, null)
                val runtime = FlutterEngine(context)
                engine = runtime
                MethodChannel(runtime.dartExecutor.binaryMessenger, BackgroundUploads.CHANNEL).setMethodCallHandler { call, reply ->
                    when (call.method) {
                        "allowed" -> reply.success(!stopped.get() && settings.getBoolean("enabled", false) &&
                            BackgroundUploads.connected(context, settings.getBoolean("wifiOnly", true)))
                        "done" -> {
                            settings.edit().putLong("lastRun", System.currentTimeMillis())
                                .putInt("errors", call.argument<Int>("errors") ?: 0).apply()
                            result.set(if (call.argument<Boolean>("retry") == true) Result.retry() else Result.success())
                            reply.success(null)
                            done.countDown()
                        }
                        else -> reply.notImplemented()
                    }
                }
                runtime.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "chorvamBackgroundUpload"),
                )
            } catch (_: Exception) {
                settings.edit().putLong("lastRun", System.currentTimeMillis()).putInt("errors", 1).apply()
                done.countDown()
            }
        }
        try {
            if (!done.await(7, TimeUnit.MINUTES)) {
                settings.edit().putLong("lastRun", System.currentTimeMillis()).putInt("errors", 1).apply()
            }
            return result.get()
        } finally {
            stopEngine()
        }
    }

    private fun stopEngine() {
        if (!stopped.compareAndSet(false, true)) return
        handler.post {
            try { engine?.destroy() }
            finally { engine = null; BackgroundUploads.release(this) }
        }
        done.countDown()
    }

    override fun onStopped() {
        stopEngine()
        super.onStopped()
    }
}
