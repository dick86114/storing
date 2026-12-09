package com.idickies.storing.reader

import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderWebViewPolicyTest {
  @Test
  fun `shared reader web view policy enables only CSS hot update scripts while keeping local access disabled`() {
    assertEquals(
      ReaderWebViewPolicy(
        javaScriptEnabled = true,
        allowFileAccess = false,
        allowContentAccess = false,
        domStorageEnabled = false,
        loadWithOverviewMode = false,
        useWideViewPort = false,
      ),
      safeReaderWebViewPolicy,
    )
  }
}
