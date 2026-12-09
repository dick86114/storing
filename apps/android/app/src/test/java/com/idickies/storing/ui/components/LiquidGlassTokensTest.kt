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
  fun `light chrome keeps the strengthened restrained readable frosted band`() {
    val panel = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Panel)
    val chrome = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Chrome)

    assertTrue(panel.surfaceAlpha >= 0.94f)
    // 底栏允许正文滚到胶囊后方，浅色 Chrome 提到 0.96 压住正文，同时仍保留半透明。
    assertTrue(chrome.surfaceAlpha >= 0.95f)
    assertTrue(chrome.surfaceAlpha < 1f)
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
    // 深色正文对比更强，Chrome 收紧到 0.94 但依旧不是全实色。
    assertTrue(chrome.surfaceAlpha >= 0.93f)
    assertTrue(chrome.surfaceAlpha < 1f)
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

  @Test
  fun `底栏玻璃叠加同色 scrim 后足以让正文不再透出`() {
    val light = liquidGlassTokens(isDark = false, role = LiquidGlassRole.Chrome)
    val dark = liquidGlassTokens(isDark = true, role = LiquidGlassRole.Chrome)
    val lightEffective = 1f - (1f - light.surfaceAlpha) * (1f - liquidGlassChromeScrimAlpha)
    val darkEffective = 1f - (1f - dark.surfaceAlpha) * (1f - liquidGlassChromeScrimAlpha)

    assertTrue("浅色实际不透明度应 >= 0.98，实际 $lightEffective", lightEffective >= 0.98f)
    assertTrue("深色实际不透明度应 >= 0.97，实际 $darkEffective", darkEffective >= 0.97f)
    // scrim 不能把材质变成全实色，仍保留克制半透明。
    assertTrue(lightEffective < 1f)
    assertTrue(darkEffective < 1f)
  }
}
