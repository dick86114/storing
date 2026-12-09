package com.idickies.storing.ui

import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.contrastRatio
import com.idickies.storing.ui.theme.resolveQiankunjiePalette
import org.junit.Assert.assertTrue
import org.junit.Test

class CollectJobToneContrastTest {
  @Test
  fun `collect job status colors stay readable on both sheet surfaces in all four themes`() {
    AppThemeStyle.entries.forEach { style ->
      listOf(true, false).forEach { dark ->
        val palette = resolveQiankunjiePalette(style, dark)
        val surfaces = listOf(palette.elevatedSurface, palette.listBackground)
        CollectJobTone.entries.forEach { tone ->
          val foreground = collectJobForeground(tone, palette)
          surfaces.forEach { surface ->
            val ratio = contrastRatio(foreground, surface)
            assertTrue(
              "$style dark=$dark tone=$tone contrast=$ratio",
              ratio >= 3.0f,
            )
          }
        }
      }
    }
  }
}
