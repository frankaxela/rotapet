package dev.samuel.rotapet

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager

enum class Place(val wire: String) { HOME("home"), CAFE("cafe"), OUTSIDE("outside") }

/**
 * Works out where the RG Rotate is from the connected Wi‑Fi:
 * home network → HOME, any other network → CAFE, no Wi‑Fi → OUTSIDE.
 *
 * Reading the SSID needs ACCESS_FINE_LOCATION (granted + location switched on) and, on
 * Android 12+, a NetworkCallback created with FLAG_INCLUDE_LOCATION_INFO. Without it the
 * SSID reads as "<unknown ssid>" and every network counts as unknown (CAFE).
 * Requires minSdk 31 (RG Rotate ships Android 12 = API 31).
 */
class PlaceMonitor(
    context: Context,
    private val isHome: (ssid: String) -> Boolean,
    private val onPlace: (Place, ssid: String?) -> Unit,
) {
    private val cm = context.getSystemService(ConnectivityManager::class.java)
    private var registered = false

    private val callback = object : ConnectivityManager.NetworkCallback(FLAG_INCLUDE_LOCATION_INFO) {
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            val ssid = (caps.transportInfo as? WifiInfo)?.ssid
                ?.removeSurrounding("\"")
                ?.takeUnless { it == WifiManager.UNKNOWN_SSID || it.isBlank() }
            onPlace(if (ssid != null && isHome(ssid)) Place.HOME else Place.CAFE, ssid)
        }

        override fun onLost(network: Network) = onPlace(Place.OUTSIDE, null)
    }

    fun start() {
        if (registered) return
        onPlace(Place.OUTSIDE, null) // until a Wi‑Fi network reports in
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .build()
        cm.registerNetworkCallback(request, callback)
        registered = true
    }

    fun stop() {
        if (!registered) return
        cm.unregisterNetworkCallback(callback)
        registered = false
    }
}
