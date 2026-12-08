package com.idickies.storing.library

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId

class ArticleTextTest {
  @Test
  fun `html entities in titles are decoded`() {
    assertEquals("A & B", decodeHtmlEntities("A &amp; B"))
    assertEquals("\"引用\"", decodeHtmlEntities("&quot;引用&quot;"))
    assertEquals("it's", decodeHtmlEntities("it&#39;s"))
    assertEquals("it's", decodeHtmlEntities("it&#x27;s"))
    assertEquals("&unknown;", decodeHtmlEntities("&unknown;"))
    assertEquals("", decodeHtmlEntities(null))
  }

  @Test
  fun `display title decodes html entities before rendering`() {
    assertEquals("A & B", ArticleCard(id = 1, title = "A &amp; B ").displayTitle)
  }

  @Test
  fun `dates render as intuitive chinese for the same year and cross-year`() {
    val zone = ZoneId.of("UTC")
    val now = LocalDate.of(2026, 12, 9)
    assertEquals(
      "12月6日 13:51",
      formatChineseArticleDate("2026-12-06T13:51:00Z", now = now, zoneId = zone),
    )
    assertEquals(
      "2025年11月28日",
      formatChineseArticleDate("2025-11-28T08:00:00Z", now = now, zoneId = zone),
    )
    assertEquals(null, formatChineseArticleDate(null))
    assertEquals(null, formatChineseArticleDate("not-a-date"))
  }

  @Test
  fun `author and source dedupe keeps one of the overlapping names`() {
    assertEquals(listOf("刘小排r"), dedupeArticleMeta(listOf("刘小排r", "刘小排")))
    assertEquals(listOf("少数派", "刘小排"), dedupeArticleMeta(listOf("少数派", "刘小排", "")))
  }

  @Test
  fun `cover and first body image dedupe ignores protocol and query parameters`() {
    assertTrue(
      isSameArticleImage(
        "https://cdn.example.com/cover.jpg?w=1200",
        "http://www.cdn.example.com/cover.jpg",
      ),
    )
    assertFalse(
      isSameArticleImage(
        "https://cdn.example.com/cover.jpg",
        "https://cdn.example.com/other.jpg",
      ),
    )
  }
}
