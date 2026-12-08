package com.senhong.ekyc_sdk.camera

/**
 * Quan ly trang thai tang do sang man hinh (Activity window screenBrightness) khi quet eKYC
 * va khoi phuc dung gia tri ban dau khi dung/thoat man hinh. Tach khoi Android Window de unit test thuan Kotlin.
 */
internal class ScreenBrightnessSession {
    companion object {
        const val STREAM_BOOST_BRIGHTNESS = 0.85f
        const val TOO_DARK_BOOST_BRIGHTNESS = 1.0f
        const val LOW_LIGHT_LUMA_THRESHOLD = 72.0
    }

    private var boosted = false
    private var previousBrightness: Float = -1.0f
    private var currentAppliedBrightness: Float = -1.0f

    fun onStreamStarted(currentWindowBrightness: Float): Float {
        if (!boosted) {
            previousBrightness = currentWindowBrightness
            boosted = true
        }
        val target = if (currentWindowBrightness >= 0f) {
            maxOf(currentWindowBrightness, STREAM_BOOST_BRIGHTNESS)
        } else {
            STREAM_BOOST_BRIGHTNESS
        }
        currentAppliedBrightness = target
        return target
    }

    fun onFrameHint(hintCode: String?): Float? {
        if (!boosted) return null
        if (hintCode == "TOO_DARK" && currentAppliedBrightness < TOO_DARK_BOOST_BRIGHTNESS) {
            currentAppliedBrightness = TOO_DARK_BOOST_BRIGHTNESS
            return TOO_DARK_BOOST_BRIGHTNESS
        }
        return null
    }

    fun onFrameBrightness(meanBrightness: Double?): Float? {
        if (!boosted || meanBrightness == null) return null
        if (meanBrightness < LOW_LIGHT_LUMA_THRESHOLD && currentAppliedBrightness < TOO_DARK_BOOST_BRIGHTNESS) {
            currentAppliedBrightness = TOO_DARK_BOOST_BRIGHTNESS
            return TOO_DARK_BOOST_BRIGHTNESS
        }
        return null
    }

    fun onManualFillLightChanged(enabled: Boolean, currentWindowBrightness: Float): Float? {
        if (enabled) {
            if (!boosted) {
                previousBrightness = currentWindowBrightness
                boosted = true
            }
            if (currentAppliedBrightness < TOO_DARK_BOOST_BRIGHTNESS) {
                currentAppliedBrightness = TOO_DARK_BOOST_BRIGHTNESS
                return TOO_DARK_BOOST_BRIGHTNESS
            }
            return null
        }
        if (!boosted) return null
        val target = maxOf(
            if (previousBrightness >= 0f) previousBrightness else 0f,
            STREAM_BOOST_BRIGHTNESS,
        )
        if (currentAppliedBrightness != target) {
            currentAppliedBrightness = target
            return target
        }
        return null
    }

    fun onRestoreRequested(): Float? {
        if (!boosted) return null
        boosted = false
        val restore = previousBrightness
        previousBrightness = -1.0f
        currentAppliedBrightness = -1.0f
        return restore
    }
}
