package io.paraplu.sizzle_wearable

import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Whether a headset is connected for media audio, and when that changes.
 *
 * A watch's own speaker is the output a game may want to avoid, so "headset"
 * here means any output that only the wearer hears: Bluetooth media (A2DP),
 * Bluetooth LE audio, a hearing aid, and on a phone a wired or USB headset.
 * **Bluetooth SCO is not counted**: it is the call channel, and a headset that
 * offers only SCO does not play media, which would then come from the speaker.
 *
 * Changes are watched with an [AudioDeviceCallback], which fires on connect
 * and disconnect, and reported on an event channel as a bool, only when the
 * answer changes. Android moves media to the speaker as soon as a headset
 * drops, so a game gating on this has to act on the event at once.
 */
internal class AudioOutput(context: Context) : EventChannel.StreamHandler {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var last: Boolean? = null

    private val callback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>?) = emit()
        override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>?) = emit()
    }

    /** Whether a headset output is connected now. */
    fun headset(): Boolean {
        val manager = audio ?: return false
        return manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .any { it.type in HEADSET_TYPES }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        last = headset()
        audio?.registerAudioDeviceCallback(callback, main)
    }

    override fun onCancel(arguments: Any?) {
        audio?.unregisterAudioDeviceCallback(callback)
        sink = null
        last = null
    }

    private fun emit() {
        val now = headset()
        if (now == last) return
        last = now
        sink?.success(now)
    }

    companion object {
        /**
         * The output types counted as a headset. The BLE, hearing-aid and
         * broadcast constants are written as numbers because they arrived
         * after API 24, this plugin's floor, and a number is the same value on
         * every API level.
         */
        private val HEADSET_TYPES = setOf(
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            23, // TYPE_HEARING_AID, API 28
            26, // TYPE_BLE_HEADSET, API 31
            27, // TYPE_BLE_SPEAKER, API 31
            30, // TYPE_BLE_BROADCAST, API 33
        )
    }
}
