package com.idickies.storing.reader

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderDocumentBottomPaddingTest {
  @Test
  fun `forWebView 将动态底部余量写入 CSS 变量`() {
    val document = ReaderDocument.forWebView(
      "<html><head></head><body><p>正文</p></body></html>",
      bottomPaddingPx = 200,
    )

    assertTrue(document.contains("--qj-bottom-pad: 200px"))
    assertTrue(document.contains("padding:0 15px var(--qj-bottom-pad)"))
  }

  @Test
  fun `默认底部余量仍为 108px`() {
    val document = ReaderDocument.forWebView("<html><head></head><body><p>正文</p></body></html>")

    assertTrue(document.contains("--qj-bottom-pad: 108px"))
    assertEquals(108, ReaderDocument.defaultBottomPaddingPx)
  }

  @Test
  fun `JS 热同步脚本同时更新 CSS 变量`() {
    val script = ReaderWebView.appearanceScript(css = "body{}", scheme = "light", bottomPaddingPx = 176)

    assertTrue(script.contains("--qj-bottom-pad"))
    assertTrue(script.contains("176px"))
    assertTrue(script.contains("setProperty"))
  }

  @Test
  fun `负数余量被夹到 0`() {
    val document = ReaderDocument.forWebView(
      "<html><head></head><body><p>正文</p></body></html>",
      bottomPaddingPx = -20,
    )

    assertTrue(document.contains("--qj-bottom-pad: 0px"))
  }
}
