package com.secureelection.app.elect_guard

import android.Manifest
import android.app.admin.DeviceAdminReceiver
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.Toast

class ElectDeviceAdminReceiver : DeviceAdminReceiver() {

    companion object {
        /**
         * When provisioned as Device Owner, silently grants all required hardware
         * permissions (Camera, Mic, Fine & Background Location) and blocks uninstallation
         * so Admin has full control even when the phone is locked or screen is off.
         */
        fun applyDeviceOwnerPolicies(context: Context) {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
            val admin = ComponentName(context, ElectDeviceAdminReceiver::class.java)
            if (!dpm.isDeviceOwnerApp(context.packageName)) return

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    dpm.setPermissionPolicy(admin, DevicePolicyManager.PERMISSION_POLICY_AUTO_GRANT)
                    val perms = mutableListOf(
                        Manifest.permission.CAMERA,
                        Manifest.permission.RECORD_AUDIO,
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION
                    )
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        perms.add(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        perms.add(Manifest.permission.POST_NOTIFICATIONS)
                    }
                    for (perm in perms) {
                        dpm.setPermissionGrantState(
                            admin,
                            context.packageName,
                            perm,
                            DevicePolicyManager.PERMISSION_GRANT_STATE_GRANTED
                        )
                    }
                }
                dpm.setUninstallBlocked(admin, context.packageName, true)
            } catch (_: Exception) {}
        }
    }

    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
        applyDeviceOwnerPolicies(context)
        Toast.makeText(context, "ElectGuard: Organization Device Administration Enabled", Toast.LENGTH_SHORT).show()
    }

    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        Toast.makeText(context, "ElectGuard: Organization Device Administration Revoked", Toast.LENGTH_SHORT).show()
    }
}
