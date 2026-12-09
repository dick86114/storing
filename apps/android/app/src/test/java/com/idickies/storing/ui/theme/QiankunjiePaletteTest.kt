package com.idickies.storing.ui.theme

import androidx.compose.ui.graphics.Color
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class QiankunjiePaletteTest {
  private val combos = AppThemeStyle.entries.flatMap { style ->
    listOf(true, false).map { dark -> style to dark }
  }

  @Test
  fun `all four theme combinations resolve a complete palette`() {
    combos.forEach { (style, dark) ->
      val palette = resolveQiankunjiePalette(style, dark)
      val colors = listOf(
        palette.canvasBackground,
        palette.listBackground,
        palette.elevatedSurface,
        palette.chromeBar,
        palette.subtleFill,
        palette.popoverSurface,
        palette.inkPrimary,
        palette.inkSecondary,
        palette.inkMuted,
        palette.hairline,
        palette.hairlineStrong,
        palette.accentGold,
        palette.accentGoldDeep,
        palette.onAccentGold,
        palette.accentSoftPill,
        palette.accentBorder,
        palette.aiGlowStart,
        palette.aiGlowEnd,
        palette.accentJade,
        palette.semanticError,
      )
      colors.forEach { color ->
        assertFalse("$style dark=$dark has an unspecified color", color == Color.Unspecified)
        assertTrue("$style dark=$dark has a zero alpha color", color.alpha > 0f)
      }
    }
  }

  @Test
  fun `primary and secondary text keep WCAG AA contrast on their surfaces`() {
    combos.forEach { (style, dark) ->
      val palette = resolveQiankunjiePalette(style, dark)
      assertTrue(
        "$style dark=$dark primary",
        contrastRatio(palette.inkPrimary, palette.canvasBackground) >= 4.5f,
      )
      assertTrue(
        "$style dark=$dark secondary",
        contrastRatio(palette.inkSecondary, palette.listBackground) >= 4.5f,
      )
      assertTrue(
        "$style dark=$dark muted",
        contrastRatio(palette.inkMuted, palette.listBackground) >= 4.5f,
      )
    }
  }

  @Test
  fun `accent text and selected controls stay readable in both themes`() {
    combos.forEach { (style, dark) ->
      val palette = resolveQiankunjiePalette(style, dark)
      assertTrue(
        "$style dark=$dark accent text",
        contrastRatio(palette.accentText, palette.canvasBackground) >= 4.5f,
      )
      assertTrue(
        "$style dark=$dark on accent fill",
        // V1 浅色主按钮使用暖金 + 白色粗体字，按大号/加粗按钮 3.0:1 验收。
        contrastRatio(palette.onAccentGold, palette.accentFill) >= 3.0f,
      )
      assertTrue(
        "$style dark=$dark accent chip text",
        contrastRatio(
          palette.accentText,
          palette.accentSoftPill.compositeOver(palette.canvasBackground),
        ) >= 4.5f,
      )
    }
  }
}
