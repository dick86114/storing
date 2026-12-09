package com.idickies.storing.ui.theme

import androidx.compose.ui.unit.sp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class QiankunjieThemeContractTest {
  @Test
  fun `body large line height no longer leaks twenty seven sp`() {
    assertTrue(QiankunjieTypography.bodyLarge.lineHeight <= 22.sp)
    assertEquals(15.sp, QiankunjieTypography.bodyLarge.fontSize)
  }

  @Test
  fun `selected secondary containers use gold text instead of jade text on gold fill`() {
    val combos = AppThemeStyle.entries.flatMap { style -> listOf(true, false).map { style to it } }
    combos.forEach { (style, dark) ->
      val palette = resolveQiankunjiePalette(style, dark)
      val scheme = palette.toColorScheme(dark)
      assertEquals(palette.accentSoftPill, scheme.secondaryContainer)
      assertEquals(palette.accentText, scheme.onSecondaryContainer)
      assertNotEquals(palette.accentJade, scheme.onSecondaryContainer)
    }
  }

  @Test
  fun `light interaction fill uses the v1 warm gold rather than the deep brown text tone`() {
    listOf(ClassicJadeLightPalette, ObsidianGoldLightPalette).forEach { palette ->
      assertEquals(palette.accentGold, palette.accentFill)
      assertTrue(palette.accentGold != palette.accentGoldDeep)
      assertTrue(palette.accentText == palette.accentGoldDeep)
    }
  }
}
