package com.idickies.storing.collect

import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.compositeOver
import com.idickies.storing.ui.theme.contrastRatio
import com.idickies.storing.ui.theme.resolveQiankunjiePalette
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareReceiverPresentationTest {
  private val combos = AppThemeStyle.entries.flatMap { style ->
    listOf(true, false).map { dark -> style to dark }
  }

  @Test
  fun `wechat hosts resolve to the wechat article channel`() {
    listOf(
      "https://mp.weixin.qq.com/s/AQG1TwoUNGqBk5EsNwGqvQ",
      "https://weixin.qq.com/s/abc",
      "http://mp.weixin.qq.com/s/xyz",
    ).forEach { url ->
      assertTrue(url, isWechatArticleUrl(url))
      assertEquals(ShareUrlChannel.WechatArticle, shareUrlChannel(url))
      assertEquals("微信正文通道", shareUrlChannel(url).label)
      assertEquals(WECHAT_SOURCE_NAME, shareUrlSourceName(url))
    }

    listOf(
      "https://github.com/nicbarker/clay",
      "https://www.sspai.com/post/98412",
      "https://weixin.qq.com.evil.example.com/s/abc",
    ).forEach { url ->
      assertFalse(url, isWechatArticleUrl(url))
      assertEquals(ShareUrlChannel.WebMirror, shareUrlChannel(url))
    }
    assertEquals("网页完整镜像", shareUrlChannel("https://github.com/nicbarker/clay").label)
    assertEquals("github.com", shareUrlSourceName("https://github.com/nicbarker/clay"))
  }

  @Test
  fun `host display strips the www prefix and tolerates invalid input`() {
    assertEquals("sspai.com", shareUrlHost("https://www.sspai.com/post/98412"))
    assertEquals("mp.weixin.qq.com", shareUrlHost("https://mp.weixin.qq.com/s/abc"))
    assertEquals("", shareUrlHost(""))
    assertEquals("", shareUrlHost("not a url"))
    assertEquals(WEB_SOURCE_NAME, shareUrlSourceName(""))
  }

  @Test
  fun `selected card background composites to a fully opaque color in every palette`() {
    combos.forEach { (style, dark) ->
      val palette = resolveQiankunjiePalette(style, dark)
      val selected = palette.accentSoftPill.compositeOver(palette.elevatedSurface)
      assertEquals("$style dark=$dark selected alpha", 1f, selected.alpha, 0.0001f)
      assertTrue(
        "$style dark=$dark primary text on selected card",
        contrastRatio(palette.inkPrimary, selected) >= 4.5f,
      )
      assertTrue(
        "$style dark=$dark secondary text on selected card",
        contrastRatio(palette.inkSecondary, selected) >= 4.5f,
      )
    }
  }

  @Test
  fun `single link never shows a selection indicator while multiple links do`() {
    assertFalse(showsLinkSelectionIndicator(urlCount = 1))
    assertTrue(showsLinkSelectionIndicator(urlCount = 2))
    assertTrue(showsLinkSelectionIndicator(urlCount = 3))
  }

  @Test
  fun `only the selected url is marked in multi-link mode`() {
    val urls = listOf("https://a.example.com/1", "https://b.example.com/2", "https://c.example.com/3")
    val selected = urls[1]
    assertEquals(listOf(selected), urls.filter { isLinkSelected(it, selected) })
    assertFalse(isLinkSelected(urls.first(), selected))
    assertFalse(isLinkSelected(urls.first(), null))
  }

  @Test
  fun `file kinds map to clear chinese labels`() {
    assertEquals(ShareFileKind.ChatArchive, shareFileKind("记录.zip"))
    assertEquals("聊天记录包", shareFileKindLabel("记录.zip"))
    assertEquals("图片附件", shareFileKindLabel("手稿.PNG"))
    assertEquals("视频附件", shareFileKindLabel("演示.mp4"))
    assertEquals("音频附件", shareFileKindLabel("语音.M4A"))
    assertEquals("文档", shareFileKindLabel("说明.pdf"))
    assertEquals("2.4 MB · 聊天记录包", shareFileSubtitle("记录.zip", 2_516_582))
    assertEquals("864 KB · 图片附件", shareFileSubtitle("手稿.png", 884_736))
  }

  @Test
  fun `share subject is only shown when it adds information beyond the url`() {
    val url = "https://mp.weixin.qq.com/s/AQG1TwoUNGqBk5EsNwGqvQ"
    assertEquals("把复杂状态收敛到单一可信源", shareTitleFromSubject("  把复杂状态收敛到单一可信源  ", url))
    assertNull(shareTitleFromSubject(url, url))
    assertNull(shareTitleFromSubject("https://example.com/story", url))
    assertNull(shareTitleFromSubject("   ", url))
    assertNull(shareTitleFromSubject(null, url))
  }
}
