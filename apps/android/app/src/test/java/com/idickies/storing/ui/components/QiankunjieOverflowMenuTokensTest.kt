package com.idickies.storing.ui.components

import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.junit.Assert.assertEquals
import org.junit.Test

class QiankunjieOverflowMenuTokensTest {
  @Test
  fun `menu surface uses the card-aligned 16 dp radius and hairline stroke`() {
    assertEquals(16.dp, QiankunjieMenuTokens.cornerRadius)
    assertEquals(0.8.dp, QiankunjieMenuTokens.hairlineWidth)
    assertEquals(0.5.dp, QiankunjieMenuTokens.dividerThickness)
  }

  @Test
  fun `menu rows are 44 dp with 14 sp text and 18 dp icons`() {
    assertEquals(44.dp, QiankunjieMenuTokens.itemHeight)
    assertEquals(14.sp, QiankunjieMenuTokens.itemFontSize)
    assertEquals(18.dp, QiankunjieMenuTokens.iconSize)
    assertEquals(11.sp, QiankunjieMenuTokens.sectionFontSize)
  }

  @Test
  fun `menu is capped at sixty percent of the screen and keeps a 12 dp edge margin`() {
    assertEquals(0.6f, QiankunjieMenuTokens.maxScreenHeightFraction)
    assertEquals(12.dp, QiankunjieMenuTokens.screenEdgeMargin)
  }
}
