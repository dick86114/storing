package com.idickies.storing.ui.components

import androidx.compose.ui.graphics.Color
import com.idickies.storing.ui.theme.ClassicJadeDarkPalette
import com.idickies.storing.ui.theme.ClassicJadeLightPalette
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LiquidGlassTokensTest {
  @Test
  fun `light chrome keeps the approved restrained 0_88 to 0_92 frosted band`() {
    val panel = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Panel)
    val chrome = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Chrome)

    assertTrue(panel.surfaceAlpha >= 0.94f)
    assertTrue(chrome.surfaceAlpha in 0.88f..0.92f)
    assertTrue(chrome.shadowElevation > panel.shadowElevation)
  }

  @Test
  fun `dark chrome is no longer an opaque box and keeps the frosted band`() {
    LiquidGlassRole.entries.forEach { role ->
      val tokens = liquidGlassTokens(isDark = true, role = role)
      assertTrue("role=$role alpha=${tokens.surfaceAlpha}", tokens.surfaceAlpha >= 0.88f)
      assertTrue("role=$role alpha=${tokens.surfaceAlpha}", tokens.surfaceAlpha < 1f)
      assertTrue(tokens.borderAlpha > 0f)
    }
    val chrome = liquidGlassTokens(isDark = true, role = LiquidGlassRole.Chrome)
    assertTrue(chrome.surfaceAlpha in 0.88f..0.92f)
  }

  @Test
  fun `accent glass stays translucent in both appearances`() {
    val lightAccent = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Accent)
    val darkAccent = liquidGlassTokens(isDark = true, role = LiquidGlassRole.Accent)

    assertTrue(lightAccent.surfaceAlpha < 1f)
    assertTrue(darkAccent.surfaceAlpha < 1f)
    assertTrue(lightAccent.borderAlpha > 0.5f)
    assertTrue(darkAccent.borderAlpha > 0.5f)
  }

  @Test
  fun `panel role never becomes a translucent glass card`() {
    assertEquals(0.96f, liquidGlassTokens(isDark = true, role = LiquidGlassRole.Panel).surfaceAlpha, 0.001f)
    assertEquals(0.96f, liquidGlassTokens(isDark = false, role = LiquidGlassRole.Panel).surfaceAlpha, 0.001f)
  }

  @Test
  fun `chrome border uses the translucent token instead of a white or heavy synthetic border`() {
    val darkBorder = liquidGlassBorderColor(ClassicJadeDarkPalette, LiquidGlassRole.Chrome)
    val lightBorder = liquidGlassBorderColor(ClassicJadeLightPalette, LiquidGlassRole.Chrome)

    assertTrue("dark chrome border alpha=${darkBorder.alpha}", darkBorder.alpha <= 0.25f)
    assertTrue("light chrome border alpha=${lightBorder.alpha}", lightBorder.alpha <= 0.25f)
    assertNotEquals(Color.White, lightBorder)
    assertEquals(ClassicJadeLightPalette.hairlineStrong, lightBorder)
  }
}
