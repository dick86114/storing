package com.idickies.storing.reader

import com.idickies.storing.library.ArticleDetail
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderDocumentDedupeTest {
  @Test
  fun `first body image equal to the cover is skipped exactly once`() {
    val article = ArticleDetail(
      id = 9,
      title = "封面去重",
      coverImage = "https://cdn.example.com/cover.jpg",
    )
    val header = ReaderDocument.buildArticleHeader(article, ReaderColorScheme.Light, isOfflineAvailable = false)
    val body = """
      <p>正文开始</p>
      <img src="https://cdn.example.com/cover.jpg?w=1200" alt="首图">
      <p>后续段落</p>
    """.trimIndent()
    val document = ReaderDocument.forWebView(body, headerHtml = header)

    assertEquals(1, Regex("cdn\\.example\\.com/cover\\.jpg").findAll(document).count())
    assertTrue(document.contains("正文开始"))
    assertTrue(document.contains("后续段落"))
  }

  @Test
  fun `different first body image is kept`() {
    val article = ArticleDetail(
      id = 10,
      title = "不同首图",
      coverImage = "https://cdn.example.com/cover.jpg",
    )
    val header = ReaderDocument.buildArticleHeader(article, ReaderColorScheme.Light, isOfflineAvailable = false)
    val document = ReaderDocument.forWebView(
      """<img src="https://cdn.example.com/body.jpg"><p>正文</p>""",
      headerHtml = header,
    )

    assertTrue(document.contains("cdn.example.com/body.jpg"))
    assertEquals(1, Regex("cdn\\.example\\.com/cover\\.jpg").findAll(document).count())
  }

  @Test
  fun `author and source that overlap render once`() {
    val header = ReaderDocument.buildArticleHeader(
      ArticleDetail(id = 11, title = "元信息", author = "刘小排", source = "刘小排r"),
      ReaderColorScheme.Light,
      isOfflineAvailable = false,
    )

    assertFalse(header.contains("刘小排r") && header.contains(">刘小排<"))
  }

  @Test
  fun `header date uses intuitive chinese formatting`() {
    val header = ReaderDocument.buildArticleHeader(
      ArticleDetail(id = 12, title = "日期", publishTime = "2026-12-06T13:51:00Z"),
      ReaderColorScheme.Light,
      isOfflineAvailable = false,
    )

    assertTrue(Regex("12月6日").containsMatchIn(header))
  }
}
