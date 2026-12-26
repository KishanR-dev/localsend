package org.localsend.localsend_app

import android.annotation.SuppressLint
import android.content.Context
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log

object WearHotspotManager {
    private const val TAG = "WearHotspotManager"
    private var reservation: WifiManager.LocalOnlyHotspotReservation? = null

    @SuppressLint("MissingPermission")
    @Synchronized
    fun startHotspot(
        context: Context,
        onReady: (ssid: String, passphrase: String) -> Unit,
        onError: (String) -> Unit,
    ) {
        val existing = reservation
        if (existing != null) {
            val creds = extractCredentials(existing)
            if (creds != null) {
                onReady(creds.first, creds.second)
                return
            }
            stopHotspot()
        }

        val wifiManager = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        if (wifiManager == null) {
            onError("WifiManager unavailable")
            return
        }

        try {
            wifiManager.startLocalOnlyHotspot(
                object : WifiManager.LocalOnlyHotspotCallback() {
                    override fun onStarted(res: WifiManager.LocalOnlyHotspotReservation) {
                        synchronized(this@WearHotspotManager) {
                            reservation = res
                        }
                        val creds = extractCredentials(res)
                        if (creds != null) {
                            onReady(creds.first, creds.second)
                        } else {
                            onError("Failed to read hotspot SSID/passphrase")
                        }
                    }

                    override fun onStopped() {
                        synchronized(this@WearHotspotManager) {
                            reservation = null
                        }
                    }

                    override fun onFailed(reason: Int) {
                        synchronized(this@WearHotspotManager) {
                            reservation = null
                        }
                        Log.w(TAG, "startLocalOnlyHotspot failed with reason=$reason")
                        onError("startLocalOnlyHotspot failed (code=$reason)")
                    }
                },
                Handler(Looper.getMainLooper()),
            )
        } catch (e: SecurityException) {
            onError("Missing Wi-Fi/Location permission on phone: ${e.message}")
        } catch (e: Exception) {
            onError("Failed to start hotspot: ${e.message}")
        }
    }

    @Synchronized
    fun stopHotspot() {
        try {
            reservation?.close()
        } catch (_: Exception) {
        }
        reservation = null
    }

    private fun extractCredentials(res: WifiManager.LocalOnlyHotspotReservation): Pair<String, String>? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val config = res.softApConfiguration
            val ssid = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                config.wifiSsid?.bytes?.toString(Charsets.UTF_8) ?: @Suppress("DEPRECATION") config.ssid
            } else {
                @Suppress("DEPRECATION")
                config.ssid
            }
            val passphrase = config.passphrase
            if (!ssid.isNullOrEmpty() && !passphrase.isNullOrEmpty()) {
                return ssid.removeSurrounding("\"") to passphrase
            }
        } else {
            @Suppress("DEPRECATION")
            val config = res.wifiConfiguration
            @Suppress("DEPRECATION")
            val ssid = config?.SSID?.removeSurrounding("\"")
            @Suppress("DEPRECATION")
            val passphrase = config?.preSharedKey?.removeSurrounding("\"")
            if (!ssid.isNullOrEmpty() && !passphrase.isNullOrEmpty()) {
                return ssid to passphrase
            }
        }
        return null
    }
}
