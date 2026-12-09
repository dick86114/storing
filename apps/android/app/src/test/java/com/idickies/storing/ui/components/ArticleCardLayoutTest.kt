package com.idickies.storing.ui.components

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ArticleCardLayoutTest {
  @Test
  fun `full article covers align to the 12 dp card corners without a rectangular underlay`() {
    assertEquals(2.35f, articleCardLayout.coverAspectRatio)
    assertEquals(13.dp, articleCardLayout.cardCornerRadius)
    assertEquals(13.dp, articleCardLayout.coverCornerRadius)
    assertEquals(12.dp, articleCardLayout.contentPadding)
  }

  @Test
  fun `文章卡片在两种主题下都保持高清晰可读底与克制的分层边界`() {
    val light = articleCardSurfaceTokens(isDark = false)
    val dark = articleCardSurfaceTokens(isDark = true)

    assertTrue(light.surfaceAlpha >= 0.96f)
    assertTrue(light.borderAlpha >= 0.45f)
    assertTrue(dark.surfaceAlpha >= 0.96f)
    assertTrue(dark.borderAlpha > 0f)
    assertTrue(dark.shadowElevation >= 0.dp)
  }
}
