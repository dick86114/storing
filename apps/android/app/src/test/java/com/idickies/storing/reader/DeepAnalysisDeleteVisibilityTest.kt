package com.idickies.storing.reader

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeepAnalysisDeleteVisibilityTest {
  @Test
  fun `no report states never expose a delete action`() {
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = null, offline = false))
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = "not_generated", offline = false))
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = "queued", offline = false))
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = "running", offline = false))
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = "failed", offline = false))
  }

  @Test
  fun `a real report or a succeeded status exposes delete`() {
    assertTrue(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = true, status = null, offline = false))
    assertTrue(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = false, status = "succeeded", offline = false))
  }

  @Test
  fun `offline reading never offers deleting a report`() {
    assertFalse(DeepAnalysisPresentation.hasDeletableDeepAnalysis(hasReport = true, status = "succeeded", offline = true))
  }
}
