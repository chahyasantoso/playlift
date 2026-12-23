package dev.chahya.playlift

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.annotation.RequiresApi

/**
 * Stands in for the app while it is out of sight and a hold or a rest runs: it shows the workout
 * counting down, and buzzes as each one ends.
 *
 * A scheduled notification does that too, but some phones (Xiaomi's) freeze an app a few seconds
 * after it leaves the screen and hold its alarms back until it is opened again. A foreground service
 * tells the phone the app is busy, and its wake lock keeps the clock going. It is there only until
 * the last of the ends, and gone as soon as the app is back.
 */
class WorkoutService : Service() {
    /** Shows [text] until [at], in ms on the wall clock; then buzzes with [title] and [body]. */
    private class End(val at: Long, val text: String, val id: Int, val title: String, val body: String)

    private val handler = Handler(Looper.getMainLooper())
    private var lock: PowerManager.WakeLock? = null
    private var ends = emptyList<End>()
    private var title = ""
    private var workoutId = 0
    private var workoutChannel = ""
    private var buzzChannel = ""

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val started = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && intent != null && run(intent)
        answer(started)
        if (!started) stopSelf()
        // Killed all the same, it stays gone: only the app knows where the workout is.
        return START_NOT_STICKY
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun run(intent: Intent): Boolean {
        val at = intent.getLongArrayExtra("at") ?: return false
        val texts = intent.getStringArrayExtra("texts") ?: return false
        val ids = intent.getIntArrayExtra("ids") ?: return false
        val titles = intent.getStringArrayExtra("titles") ?: return false
        val bodies = intent.getStringArrayExtra("bodies") ?: return false
        if (at.isEmpty()) return false
        ends = at.indices.map { End(at[it], texts[it], ids[it], titles[it], bodies[it]) }
        title = intent.getStringExtra("title") ?: ""
        workoutId = intent.getIntExtra("workoutId", 0)
        workoutChannel = intent.getStringExtra("workoutChannel") ?: return false
        buzzChannel = intent.getStringExtra("buzzChannel") ?: return false
        try {
            val notice = workout(ends.first())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(workoutId, notice, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(workoutId, notice)
            }
        } catch (error: RuntimeException) {
            // Not allowed just now: the app schedules its notifications instead.
            Log.w("Playlift", "The workout's service could not start", error)
            return false
        }
        release()
        lock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "playlift:workout")
            .apply {
                setReferenceCounted(false)
                acquire(maxOf(0, ends.last().at - System.currentTimeMillis()) + 10_000)
            }
        handler.removeCallbacksAndMessages(null)
        waitForNext()
        return true
    }

    /** Waits for the first of [ends], by the time of day, and moves on to the one after it. */
    @RequiresApi(Build.VERSION_CODES.O)
    private fun waitForNext() {
        val end = ends.first()
        val left = end.at - System.currentTimeMillis()
        if (left > 0) {
            handler.postDelayed(::waitForNext, left)
            return
        }
        val notifications = getSystemService(NotificationManager::class.java)
        notifications.notify(end.id, buzz(end))
        ends = ends.drop(1)
        if (ends.isEmpty()) {
            stopSelf()
        } else {
            notifications.notify(workoutId, workout(ends.first()))
            waitForNext()
        }
    }

    /** The workout in progress, silent, counting down to [end]. */
    @RequiresApi(Build.VERSION_CODES.O)
    private fun workout(end: End): Notification =
        Notification.Builder(this, workoutChannel)
            .setSmallIcon(R.drawable.ic_stat_plate)
            .setContentTitle(title)
            .setContentText(end.text)
            .setContentIntent(open())
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setShowWhen(true)
            .setWhen(end.at)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .apply {
                // Android 12 and later would otherwise wait up to 10 seconds to show it.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                }
            }
            .build()

    /** What buzzes as [end] comes; how it buzzes is its channel's. */
    @RequiresApi(Build.VERSION_CODES.O)
    private fun buzz(end: End): Notification =
        Notification.Builder(this, buzzChannel)
            .setSmallIcon(R.drawable.ic_stat_plate)
            .setContentTitle(end.title)
            .setContentText(end.body)
            .setContentIntent(open())
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .build()

    /** Opens the app where it was. */
    private fun open(): PendingIntent? =
        packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(
                this, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        }

    private fun release() {
        lock?.let { if (it.isHeld) it.release() }
        lock = null
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        release()
        answer(false)
        super.onDestroy()
    }

    companion object {
        /** Waits to hear whether the service runs. Only touched on the main thread. */
        private var onStarted: ((Boolean) -> Unit)? = null

        private fun answer(started: Boolean) {
            val waiting = onStarted
            onStarted = null
            waiting?.invoke(started)
        }

        /**
         * Runs the service with [asked] ("title", "ends", and so on, as RealPhone sends it), and
         * tells [done] whether the phone let it.
         */
        fun start(context: Context, asked: Map<String, Any?>?, done: (Boolean) -> Unit) {
            val ends = (asked?.get("ends") as? List<*>)?.filterIsInstance<Map<*, *>>().orEmpty()
            if (asked == null || ends.isEmpty()) return done(false)
            fun texts(key: String) = Array(ends.size) { ends[it][key] as? String ?: "" }
            val intent = Intent(context, WorkoutService::class.java)
                .putExtra("title", asked["title"] as? String)
                .putExtra("workoutId", (asked["workoutId"] as Number).toInt())
                .putExtra("workoutChannel", asked["workoutChannel"] as? String)
                .putExtra("buzzChannel", asked["buzzChannel"] as? String)
                .putExtra("at", LongArray(ends.size) { (ends[it]["at"] as Number).toLong() })
                .putExtra("ids", IntArray(ends.size) { (ends[it]["id"] as Number).toInt() })
                .putExtra("texts", texts("text"))
                .putExtra("titles", texts("title"))
                .putExtra("bodies", texts("body"))
            answer(false)
            onStarted = done
            try {
                // Not startForegroundService: the app has only just left the screen, so this is
                // allowed, and a quick return may stop it before it has shown its notification.
                if (context.startService(intent) == null) answer(false)
            } catch (error: RuntimeException) {
                Log.w("Playlift", "The workout's service could not start", error)
                answer(false)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, WorkoutService::class.java))
        }
    }
}
