package dev.samuel.rotapet

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService

/**
 * Empty listener: Android only shares other apps' media sessions with an app that holds
 * notification access, and that access is granted to a NotificationListenerService.
 * (Settings → Apps → Special app access → Notification access, or via adb.)
 */
class MediaListener : NotificationListenerService()

/** What Spotify is playing right now; [track] is null unless it is actually playing. */
class NowPlaying(private val context: Context, private val onChange: () -> Unit) {
    data class Track(val title: String, val artist: String)

    var track: Track? = null
        private set

    private val main = Handler(Looper.getMainLooper())
    private val sessions = context.getSystemService(MediaSessionManager::class.java)
    private val component = ComponentName(context, MediaListener::class.java)
    private var controller: MediaController? = null
    private var listening = false

    private val callback = object : MediaController.Callback() {
        override fun onPlaybackStateChanged(state: PlaybackState?) = update()
        override fun onMetadataChanged(metadata: MediaMetadata?) = update()
        override fun onSessionDestroyed() = attach(null)
    }

    private val sessionsChanged = MediaSessionManager.OnActiveSessionsChangedListener { list ->
        attach(list?.firstOrNull { it.packageName == SPOTIFY })
    }

    val hasAccess: Boolean
        get() = context.getSystemService(NotificationManager::class.java)
            .isNotificationListenerAccessGranted(component)

    fun start() {
        if (listening || !hasAccess) return
        try {
            sessions.addOnActiveSessionsChangedListener(sessionsChanged, component, main)
            listening = true
            attach(sessions.getActiveSessions(component).firstOrNull { it.packageName == SPOTIFY })
        } catch (_: SecurityException) {
            listening = false // access was revoked in between
        }
    }

    fun stop() {
        if (listening) sessions.removeOnActiveSessionsChangedListener(sessionsChanged)
        listening = false
        attach(null)
    }

    private fun attach(c: MediaController?) {
        if (c?.sessionToken == controller?.sessionToken && c != null) return
        controller?.unregisterCallback(callback)
        controller = c
        c?.registerCallback(callback, main)
        update()
    }

    private fun update() {
        val c = controller
        val md = c?.metadata
        val next = if (c?.playbackState?.state == PlaybackState.STATE_PLAYING && md != null) {
            Track(
                md.getString(MediaMetadata.METADATA_KEY_TITLE).orEmpty(),
                md.getString(MediaMetadata.METADATA_KEY_ARTIST).orEmpty(),
            )
        } else {
            null
        }
        if (next != track) {
            track = next
            onChange()
        }
    }

    private companion object {
        const val SPOTIFY = "com.spotify.music"
    }
}
