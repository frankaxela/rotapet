package dev.samuel.rotapet

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.KeyEvent
import android.view.Surface
import android.view.View
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * Hosts the Flutter UI and wires it to the Kotlin "backend":
 *  - rotapet/commands (MethodChannel): actions from Flutter, each returns Boolean (accepted?)
 *  - rotapet/state    (EventChannel):  pet + place snapshot to Flutter
 */
class MainActivity : FlutterActivity() {
    private val scope = MainScope()
    private val prefs by lazy { getSharedPreferences("rotapet", MODE_PRIVATE) }
    private val store by lazy { PetStore(prefs) }
    private val homes by lazy { HomeNetworks(prefs) }
    private val engine by lazy {
        PetEngine(store.load() ?: PetState.newEgg(System.currentTimeMillis()))
    }
    private val placeMonitor by lazy {
        PlaceMonitor(this, isHome = homes::contains) { p, s ->
            runOnUiThread {
                place = p
                ssid = s
                push()
            }
        }
    }

    private var place = Place.OUTSIDE
    private var ssid: String? = null
    private var sink: EventChannel.EventSink? = null
    private lateinit var sfx: Sfx
    private val nowPlaying: NowPlaying by lazy {
        NowPlaying(this) {
            engine.setMusic(nowPlaying.track != null) // music slowly cheers the pet up
            push()
        }
    }
    private var lastSnapshot: Map<String, Any?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        sfx = Sfx(this, prefs)

        MethodChannel(messenger, "rotapet/commands").setMethodCallHandler { call, result ->
            // Sound commands don't touch the pet.
            when (call.method) {
                "sfx" -> return@setMethodCallHandler result.success(sfx.play(call.argument<String>("name") ?: ""))
                "toggleSound" -> {
                    sfx.enabled = !sfx.enabled
                    push()
                    return@setMethodCallHandler result.success(sfx.enabled)
                }
            }
            engine.tick()
            val ok: Boolean = when (call.method) {
                "feedMeal" -> engine.feedMeal()
                "feedSnack" -> engine.feedSnack()
                "play" -> engine.play(call.argument<Boolean>("won") == true)
                "runFinished" -> engine.finishRun(
                    won = call.argument<Boolean>("won") == true,
                    meals = call.argument<Int>("meals") ?: 0,
                    snacks = call.argument<Int>("snacks") ?: 0,
                    clothes = call.argument<List<String>>("clothes") ?: emptyList(),
                )
                "lights" -> engine.toggleLights()
                "medicine" -> engine.medicine()
                "clean" -> engine.clean()
                "discipline" -> engine.discipline()
                "newEgg" -> {
                    engine.newEgg()
                    true
                }
                "markHome" -> ssid?.let {
                    homes.add(it)
                    place = Place.HOME
                    true
                } ?: false
                "clearHomes" -> {
                    homes.clear()
                    if (place == Place.HOME) place = Place.CAFE
                    true
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            store.save(engine.state)
            push()
            result.success(ok)
        }

        EventChannel(messenger, "rotapet/state").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    sink = events
                    push()
                }

                override fun onCancel(arguments: Any?) {
                    sink = null
                }
            },
        )

        // Simulation clock: catches up on launch, then advances minute by minute.
        scope.launch {
            while (isActive) {
                if (engine.tick()) {
                    store.save(engine.state)
                    push()
                }
                delay(15_000)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        registerReceiver(locationSwitch, IntentFilter(LocationManager.MODE_CHANGED_ACTION))
        rotation = display?.rotation ?: -1
        updateKeepAwake()
        push() // the screen may have swivelled while we were stopped: tell Flutter
        getSystemService(DisplayManager::class.java).registerDisplayListener(displayListener, main)
        nowPlaying.start()
        if (hasLocation()) {
            placeMonitor.start()
        } else {
            requestPermissions(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION), REQ_LOCATION)
        }
    }

    override fun onStop() {
        unregisterReceiver(locationSwitch)
        getSystemService(DisplayManager::class.java).unregisterDisplayListener(displayListener)
        // nowPlaying keeps listening in the background: music counts while the app is alive
        placeMonitor.stop()
        super.onStop()
    }

    /** The system location switch gates the SSID: re-read the Wi‑Fi when it flips. */
    private val locationSwitch = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            placeMonitor.stop()
            placeMonitor.start()
            push()
        }
    }

    /**
     * The RG Rotate's hinge reports the screen swivel as keys: F12 goes down when the turn
     * starts, F9 taps when it clicks into place. Sound only, no stat change.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0 && ::sfx.isInitialized) {
            when (event.keyCode) {
                KeyEvent.KEYCODE_F12 -> {
                    spinSoundAt = System.currentTimeMillis()
                    sfx.play("spin")
                }
                KeyEvent.KEYCODE_F9 -> swivelFinished("hinge key")
            }
        }
        return super.dispatchKeyEvent(event)
    }

    // The firmware may keep the hinge keys to itself, so a display-rotation change also
    // counts as a finished swivel. Whichever arrives first wins; the other is ignored.
    private var spinSoundAt = 0L
    private var lastSwivelAt = 0L
    private var rotation = -1

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayChanged(displayId: Int) {
            val r = display?.rotation ?: return
            updateKeepAwake()
            if (r == rotation) return
            val before = rotation
            rotation = r
            if (before != -1) swivelFinished("rotation $before→$r")
            // Always deliver the new rotation (it switches the run screen), even when the
            // swivel sound is still inside its debounce.
            engine.tick()
            push()
        }
        override fun onDisplayAdded(displayId: Int) = Unit
        override fun onDisplayRemoved(displayId: Int) = Unit
    }

    /** Pet screen (closed): never let the display sleep. Opened (a run): normal timeout. */
    private fun updateKeepAwake() {
        if (display?.rotation == PET_ROTATION) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    /** Swivel sounds, debounced (hinge key and rotation change both report one swivel). */
    private fun swivelFinished(source: String) {
        val t = System.currentTimeMillis()
        if (t - lastSwivelAt < 3_000) return
        lastSwivelAt = t
        Log.d(TAG, "screen swivel finished ($source)")
        if (::sfx.isInitialized) {
            if (t - spinSoundAt > 6_000) sfx.play("spin") // no F12 seen: whoosh now
            main.postDelayed({ sfx.play("land") }, 250)
        }
    }

    private val main = Handler(Looper.getMainLooper())

    /**
     * Give the FlutterView key focus up front (also in touch mode). Otherwise the first
     * button press after launch or a dialog is spent focusing the view and never reaches
     * the game.
     */
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            findViewById<View>(FLUTTER_VIEW_ID)?.apply {
                isFocusableInTouchMode = true
                requestFocus()
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        nowPlaying.stop()
        if (::sfx.isInitialized) sfx.release()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION) {
            placeMonitor.stop()
            placeMonitor.start() // works either way; without permission every Wi‑Fi is "unknown"
        }
    }

    private fun hasLocation() =
        checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    private fun locationOn() = getSystemService(LocationManager::class.java).isLocationEnabled

    private fun push() {
        val snapshot = engine.snapshot()
        if (::sfx.isInitialized) {
            lastSnapshot?.let { Sfx.eventFor(it, snapshot) }?.let(sfx::play)
            lastSnapshot = snapshot
        }
        sink?.success(
            snapshot + mapOf(
                "soundOn" to (::sfx.isInitialized && sfx.enabled),
                "musicTitle" to nowPlaying.track?.title,
                "musicArtist" to nowPlaying.track?.artist,
                "musicAccess" to nowPlaying.hasAccess,
                "screenRotation" to (display?.rotation ?: PET_ROTATION), // 0 = opened (run), 1 = closed (pet)
                "place" to place.wire,
                "placeKnown" to (hasLocation() && locationOn()),
                "onWifi" to (place != Place.OUTSIDE),
                "homeCount" to homes.count(),
            ),
        )
    }

    private companion object {
        const val REQ_LOCATION = 42

        /**
         * The RG Rotate reports display rotation 1 when closed (pet screen) and 0 when
         * opened with the buttons exposed (run screen; Flutter's `kRunRotation`).
         */
        const val PET_ROTATION = Surface.ROTATION_90
        const val TAG = "Rotapet"
    }
}
