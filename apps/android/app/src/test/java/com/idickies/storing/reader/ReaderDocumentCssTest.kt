package com.idickies.storing.reader

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderDocumentCssTest {
  @Test
  fun `translucent palette tokens survive as rgba instead of opaque hex`() {
    val document = ReaderDocument.forWebView(
      "<html><head></head><body><p>正文</p></body></html>",
      ReaderColorScheme.Dark,
    )

    assertTrue(document.contains("--qj-hairline: rgba("))
    assertTrue(document.contains("--qj-gold-border: rgba("))
    assertTrue(document.contains("--qj-ai-start: rgba("))
  }

  @Test
  fun `header is injected after body open and article resets are scoped`() {
    val document = ReaderDocument.forWebView(
      "<!doctype html><html><head><title>原文</title></head><body><p style=\"color:#222\">正文</p></body></html>",
      headerHtml = "<div class=\"qj-header\"><h1 class=\"qj-title\">标题</h1></div>",
    )

    val bodyOpen = document.indexOf("<body")
    val header = document.indexOf("<div class=\"qj-header\">")
    val articleBody = document.indexOf("<div class=\"qj-article-body\">")
    assertTrue(bodyOpen >= 0)
    assertTrue("header must be after <body>", header > bodyOpen)
    assertTrue("article body wrapper after header", articleBody > header)
    assertFalse("global background reset must not hit the header", document.contains("\n  body *:not(img)"))
    assertTrue(document.contains(".qj-article-body *:not(img)"))
    assertTrue(document.contains(".qj-ai-label { font-size:11.5px; font-weight:700; color:var(--qj-gold); }"))
  }

  @Test
  fun `ai card and first paragraph keep the compact v1 vertical rhythm`() {
    val document = ReaderDocument.forWebView("<html><head></head><body><p>正文</p></body></html>")

    assertTrue(document.contains(".qj-header { padding:12px 0 0; margin-bottom:8px; }"))
    assertTrue(document.contains(".qj-ai-divider { display:flex; align-items:center; gap:10px; margin:12px 0 10px;"))
    assertTrue(document.contains(".qj-article-body > :first-child, .qj-article-body > :first-child > :first-child { margin-top:0 !important; padding-top:0 !important; }"))
    assertTrue(document.contains("padding:0 15px var(--qj-bottom-pad)"))
  }
}
