package org.localsend.localsend_app

import android.util.Log
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import org.json.JSONObject

class WearHotspotService : WearableListenerService() {
    companion object {
        private const val TAG = "WearHotspotService"
        const val PATH_START_HOTSPOT = "/localsend/start_hotspot"
        const val PATH_STOP_HOTSPOT = "/localsend/stop_hotspot"
        const val PATH_HOTSPOT_INFO = "/localsend/hotspot_info"
        const val PATH_HOTSPOT_ERROR = "/localsend/hotspot_error"
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        when (messageEvent.path) {
            PATH_START_HOTSPOT -> {
                val sourceNodeId = messageEvent.sourceNodeId
                Log.i(TAG, "Received start_hotspot from $sourceNodeId")
                WearHotspotManager.startHotspot(
                    context = applicationContext,
                    onReady = { ssid, passphrase ->
                        Log.i(TAG, "Hotspot ready: ssid=$ssid, sending info to $sourceNodeId")
                        val payload = JSONObject().apply {
                            put("ssid", ssid)
                            put("passphrase", passphrase)
                        }.toString().toByteArray(Charsets.UTF_8)
                        Wearable.getMessageClient(applicationContext)
                            .sendMessage(sourceNodeId, PATH_HOTSPOT_INFO, payload)
                            .addOnFailureListener { e ->
                                Log.e(TAG, "Failed to send hotspot_info", e)
                            }
                    },
                    onError = { error ->
                        Log.w(TAG, "Hotspot start error: $error")
                        Wearable.getMessageClient(applicationContext)
                            .sendMessage(sourceNodeId, PATH_HOTSPOT_ERROR, error.toByteArray(Charsets.UTF_8))
                    },
                )
            }

            PATH_STOP_HOTSPOT -> {
                Log.i(TAG, "Received stop_hotspot")
                WearHotspotManager.stopHotspot()
            }
        }
    }
}
