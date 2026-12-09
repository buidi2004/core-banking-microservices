package com.senhong.bank.core.designsystem.theme

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SenThemePresetsTest {

    @Test
    fun allSixOfficialPresetsAreRegistered() {
        assertEquals(6, SenThemePresets.all.size)
        assertEquals("sen_sapphire", SenThemePresets.defaultPreset.id)
        assertEquals("halong_emerald", SenThemePresets.byId("halong_emerald").id)
        assertEquals("sen_sapphire", SenThemePresets.byId("unknown_id").id)
    }

    @Test
    fun resolveTokens_switchesDarkModeAndRestoresSelectedPresetWhenOff() {
        val emeraldLight = SenThemePresets.resolveTokens(
            presetId = "halong_emerald",
            isDarkMode = false,
            buttonFinish = AppButtonFinish.GRADIENT,
        )
        assertFalse(emeraldLight.isDark)
        assertEquals("halong_emerald", emeraldLight.presetId)
        assertEquals(AppButtonFinish.GRADIENT, emeraldLight.buttonFinish)

        val dark = SenThemePresets.resolveTokens(
            presetId = "halong_emerald",
            isDarkMode = true,
            buttonFinish = AppButtonFinish.TINTED_GLASS,
        )
        assertTrue(dark.isDark)
        assertEquals(AppButtonFinish.TINTED_GLASS, dark.buttonFinish)

        val restored = SenThemePresets.resolveTokens(
            presetId = "halong_emerald",
            isDarkMode = false,
        )
        assertFalse(restored.isDark)
        assertEquals("halong_emerald", restored.presetId)
    }
}
