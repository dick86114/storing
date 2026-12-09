package com.idickies.storing.reader

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderLinkGateTest {
  @Test
  fun `only a real user tap on a main frame http link opens the external browser`() {
    assertTrue(shouldOpenExternalLink("https://example.com/a", isForMainFrame = true, hasGesture = true))
    assertTrue(shouldOpenExternalLink("http://example.com/a", isForMainFrame = true, hasGesture = true))
  }

  @Test
  fun `redirects scripts and non main frame loads stay inside the reader`() {
    assertFalse(shouldOpenExternalLink("https://example.com/a", isForMainFrame = true, hasGesture = false))
    assertFalse(shouldOpenExternalLink("https://example.com/a", isForMainFrame = false, hasGesture = true))
    assertFalse(shouldOpenExternalLink("about:blank", isForMainFrame = true, hasGesture = true))
    assertFalse(shouldOpenExternalLink("qiankunjie://category-reason", isForMainFrame = true, hasGesture = true))
    assertFalse(shouldOpenExternalLink(null, isForMainFrame = true, hasGesture = true))
  }
}
