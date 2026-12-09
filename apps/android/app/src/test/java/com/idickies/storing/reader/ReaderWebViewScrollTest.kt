package com.idickies.storing.reader

import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderWebViewScrollTest {
  @Test
  fun `css content height is converted to physical pixels before computing progress`() {
    // 1000 CSS px × 3 device scale = 3000 physical px; viewport 1000 px; scroll 1000 px => 50%.
    assertEquals(
      0.5f,
      ReaderWebView.readerScrollProgress(
        scrollY = 1000,
        contentHeightCss = 1000,
        scale = 3f,
        viewHeightPx = 1000,
      ),
      0.001f,
    )
  }

  @Test
  fun `short articles clamp to zero progress and restore target stays in range`() {
    assertEquals(
      0f,
      ReaderWebView.readerScrollProgress(
        scrollY = 120,
        contentHeightCss = 400,
        scale = 2f,
        viewHeightPx = 1000,
      ),
      0.001f,
    )
    assertEquals(
      0,
      ReaderWebView.readerScrollTarget(
        percentage = 0.6f,
        contentHeightCss = 400,
        scale = 2f,
        viewHeightPx = 1000,
      ),
    )
  }

  @Test
  fun `restore target maps percentage to scaled scroll range`() {
    assertEquals(
      900,
      ReaderWebView.readerScrollTarget(
        percentage = 0.5f,
        contentHeightCss = 1000,
        scale = 2f,
        viewHeightPx = 200,
      ),
    )
  }
}
