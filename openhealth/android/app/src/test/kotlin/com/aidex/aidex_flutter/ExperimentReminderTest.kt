package com.aidex.aidex_flutter

import org.junit.Assert.*
import org.junit.Test

class ExperimentReminderTest {
    private val at = 2_000_000_000_000L
    private val arguments = mapOf("at" to at, "body" to "Your next step is ready.")

    @Test fun acceptsOnlyTheReminderEnvelope() {
        assertEquals(at, ExperimentReminder.parse(arguments)?.at)
        assertNull(ExperimentReminder.parse(arguments + ("extra" to true)))
        assertNull(ExperimentReminder.parse(arguments + ("body" to " ")))
        assertNull(ExperimentReminder.parse(arguments + ("at" to "later")))
        assertNull(ExperimentReminder.parse(null))
    }

    @Test fun waitsForTheDeadlineAndDropsStaleAlarms() {
        val request = requireNotNull(ExperimentReminder.parse(arguments))
        assertFalse(request.canSchedule(at - 7_200_001L))
        assertTrue(request.canSchedule(at - 60_000L))
        assertFalse(request.canSchedule(at))
        assertFalse(request.canDeliver(at - 1))
        assertTrue(request.canDeliver(at))
        assertTrue(request.canDeliver(at + 1_799_999L))
        assertFalse(request.canDeliver(at + 1_800_000L))
    }
}
