package com.secureelection.app.elect_guard

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.content.ContextCompat

/**
 * Silent START_STICKY foreground service (IMPORTANCE_MIN: no sound, no popup, hidden on lock screen).
 * Required on Android 11-14+ so Exit Node WebSockets, GPS, Mic, and Camera stay active in background.
 */
class ElectBackgroundKeepAliveService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        promoteToSilentForeground()
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "ElectGuard::NodeKeepAliveLock"
        ).apply {
            setReferenceCounted(false)
            if (!isHeld) {
                acquire(6 * 60 * 60 * 1000L)
            }
        }
    }

    private fun promoteToSilentForeground() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channelId = "electguard_bg_silent"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(channelId) == null) {
            val ch = NotificationChannel(
                channelId,
                "System Sync",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_SECRET
            }
            nm.createNotificationChannel(ch)
        }

        val notification = Notification.Builder(this, channelId)
            .setContentTitle("ElectGuard")
            .setContentText("Node active")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            var fgType = 0
            if (hasPerm(Manifest.permission.CAMERA)) {
                fgType = fgType or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
            }
            if (hasPerm(Manifest.permission.RECORD_AUDIO)) {
                fgType = fgType or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            if (hasPerm(Manifest.permission.ACCESS_FINE_LOCATION) ||
                hasPerm(Manifest.permission.ACCESS_COARSE_LOCATION)
            ) {
                fgType = fgType or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            }
            try {
                if (fgType != 0) {
                    startForeground(1001, notification, fgType)
                } else {
                    startForeground(1001, notification)
                }
            } catch (_: Exception) {
                // On Android 14+, camera/mic/location FGS types require runtime permission first.
                try {
                    startForeground(1001, notification)
                } catch (_: Exception) {}
            }
        } else {
            startForeground(1001, notification)
        }
    }

    private fun hasPerm(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        promoteToSilentForeground()
        wakeLock?.let {
            if (!it.isHeld) {
                it.acquire(6 * 60 * 60 * 1000L)
            }
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        val restartIntent = Intent(applicationContext, ElectBackgroundKeepAliveService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            applicationContext.startForegroundService(restartIntent)
        } else {
            applicationContext.startService(restartIntent)
        }
    }

    override fun onDestroy() {
        wakeLock?.let {
            if (it.isHeld) it.release()
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
