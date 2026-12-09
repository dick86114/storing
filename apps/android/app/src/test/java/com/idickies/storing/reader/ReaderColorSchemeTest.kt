package com.idickies.storing.reader

import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderColorSchemeTest {
  @Test
  fun `dark reader document preserves structure and applies the book theme canvas`() {
    val document = ReaderDocument.forWebView(
      "<html><head></head><body><p style=\"color:#222;background:#fff\">正文</p></body></html>",
      ReaderColorScheme.Dark,
    )

    assertTrue(document.contains("padding:0 15px var(--qj-bottom-pad)"))
    assertTrue(document.contains("--qj-bottom-pad: 108px"))
    assertTrue(document.contains("--qj-bg: #0B1211"))
    assertTrue(document.contains("--qj-text: #EFECE6"))
    assertTrue(document.contains("color-scheme:dark"))
    assertTrue(document.contains("style=\"color:#222;background:#fff\""))
  }

  @Test
  fun `obsidian theme resolves its own dark canvas tokens`() {
    val document = ReaderDocument.forWebView(
      "<html><head></head><body><p>正文</p></body></html>",
      ReaderColorScheme.Dark,
      themeStyle = com.idickies.storing.ui.theme.AppThemeStyle.ObsidianGold,
    )

    assertTrue(document.contains("--qj-bg: #0C0F15"))
    assertTrue(document.contains("--qj-text: #F2F4F8"))
  }
}
