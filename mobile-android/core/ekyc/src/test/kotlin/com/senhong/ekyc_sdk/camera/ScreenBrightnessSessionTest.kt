package com.senhong.ekyc_sdk.camera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ScreenBrightnessSessionTest {

    @Test
    fun faceScanBrightness_boostsOnStreamTooDarkAndFillLight_thenRestoresExactPreviousValue() {
        val session = ScreenBrightnessSession()
        assertEquals(0.85f, session.onStreamStarted(0.35f), 0.0001f)
        assertNull(session.onFrameHint("OK"))
        assertEquals(1.0f, session.onFrameBrightness(48.0) ?: -1f, 0.0001f)
        assertEquals(0.35f, session.onRestoreRequested() ?: -1f, 0.0001f)
        assertNull(session.onRestoreRequested())
    }

    @Test
    fun faceScanBrightness_preservesHigherUserBrightness_andHandlesFillLightToggle() {
        val session = ScreenBrightnessSession()
        assertEquals(0.95f, session.onStreamStarted(0.95f), 0.0001f)
        assertEquals(1.0f, session.onManualFillLightChanged(true, 0.95f) ?: -1f, 0.0001f)
        assertEquals(0.95f, session.onManualFillLightChanged(false, 1.0f) ?: -1f, 0.0001f)
        assertEquals(1.0f, session.onFrameHint("TOO_DARK") ?: -1f, 0.0001f)
        assertEquals(0.95f, session.onRestoreRequested() ?: -1f, 0.0001f)
    }
}
