package com.secureelection.app.elect_guard

import android.app.admin.DeviceAdminService
import android.content.Intent
import android.os.Build

/**
 * Official Android 8+ DeviceAdminService.
 * When ElectGuard is provisioned as Device Owner (or Profile Owner), Android
 * permanently binds this service in the background, applies silent Device Owner
 * permissions, and keeps the background keep-alive service running across reboots.
 */
class ElectDeviceAdminService : DeviceAdminService() {
    override fun onCreate() {
        super.onCreate()
        ElectDeviceAdminReceiver.applyDeviceOwnerPolicies(this)
        val svcIntent = Intent(this, ElectBackgroundKeepAliveService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(svcIntent)
        } else {
            startService(svcIntent)
        }
    }
}
