package com.idickies.storing.ui.theme

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class AppearancePreferencesTest {
  @Test
  fun `theme style and ui scale survive a persistence round trip`() {
    val storage = InMemoryAppearanceStorage()
    val first = AppearancePreferences(storage)
    first.setThemeStyle(AppThemeStyle.ObsidianGold)
    first.setUiScale(UiScalePreset.Large)
    first.setShowReaderProgress(false)
    first.setThemeMode(ThemeMode.Dark)

    val restored = AppearancePreferences(storage)
    assertEquals(AppThemeStyle.ObsidianGold, restored.themeStyle.value)
    assertEquals(UiScalePreset.Large, restored.uiScale.value)
    assertFalse(restored.showReaderProgress.value)
    assertEquals(ThemeMode.Dark, restored.themeMode.value)
  }

  @Test
  fun `unknown persisted values fall back to the safe defaults`() {
    val storage = InMemoryAppearanceStorage(
      initial = mapOf(
        "theme_style" to "unknown",
        "ui_scale" to "gigantic",
        "theme_mode" to "sepia",
      ),
      initialBooleans = mapOf("show_reader_progress" to true),
    )
    val preferences = AppearancePreferences(storage)

    assertEquals(AppThemeStyle.ClassicJade, preferences.themeStyle.value)
    assertEquals(UiScalePreset.Standard, preferences.uiScale.value)
    assertEquals(ThemeMode.System, preferences.themeMode.value)
    assertEquals(true, preferences.showReaderProgress.value)
  }

  @Test
  fun `ui scale presets keep the approved three-step scale`() {
    assertEquals(0.92f, UiScalePreset.Compact.scale)
    assertEquals(1.00f, UiScalePreset.Standard.scale)
    assertEquals(1.10f, UiScalePreset.Large.scale)
  }
}
