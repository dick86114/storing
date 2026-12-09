package com.idickies.storing.ui

import com.idickies.storing.reader.shouldOpenExternalLink
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ExternalJumpConfirmationTest {
  @Test
  fun `only real user initiated main frame web links reach the confirmation state`() {
    assertTrue(shouldOpenExternalLink("https://example.com/a", isForMainFrame = true, hasGesture = true))
    assertFalse(shouldOpenExternalLink("https://example.com/a", isForMainFrame = true, hasGesture = false))
    assertFalse(shouldOpenExternalLink("https://example.com/a", isForMainFrame = false, hasGesture = true))
    assertFalse(shouldOpenExternalLink("qiankunjie://internal", isForMainFrame = true, hasGesture = true))

    assertNotNull(ExternalJumpPresentation.pending("https://example.com/a", ExternalJumpSource.InlineLink))
    assertNull(ExternalJumpPresentation.pending("qiankunjie://internal", ExternalJumpSource.Original))
    assertNull(ExternalJumpPresentation.pending(null, ExternalJumpSource.Original))
  }

  @Test
  fun `bottom bar original and inline links use distinct confirmation titles`() {
    assertEquals("准备跳转原文", ExternalJumpPresentation.title(ExternalJumpSource.Original))
    assertEquals("准备打开外部链接", ExternalJumpPresentation.title(ExternalJumpSource.InlineLink))
    assertEquals("即将离开乾坤戒，在外部浏览器中打开以下网页，是否允许？", ExternalJumpPresentation.MESSAGE)
  }

  @Test
  fun `confirmation preview extracts the host safely`() {
    assertEquals("example.com", ExternalJumpPresentation.host("https://example.com/path?q=1"))
    assertEquals("sub.example.com", ExternalJumpPresentation.host("http://sub.example.com:8080/x"))
    assertEquals("not a url", ExternalJumpPresentation.host("not a url"))
  }
}
