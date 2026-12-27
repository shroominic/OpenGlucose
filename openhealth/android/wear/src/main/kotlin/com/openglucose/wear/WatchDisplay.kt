package com.openglucose.wear

/** All calls come from the main looper. The watch app stores no readings on disk. */
internal class WatchDisplay {
    private var lastChange = 0L
    private var reading: WearReading? = null

    fun apply(message: WearMessage, active: Boolean): Boolean {
        if (message.sentAtMs <= lastChange) return false
        lastChange = message.sentAtMs
        reading = message.reading.takeIf { active }
        return active || message.reading == null
    }

    fun clear(now: Long) {
        lastChange = maxOf(lastChange, now)
        reading = null
    }

    fun current(now: Long): WearReading? {
        if (reading?.isCurrent(now) == false) clear(now)
        return reading
    }
}
