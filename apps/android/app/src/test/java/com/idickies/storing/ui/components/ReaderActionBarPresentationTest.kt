package com.idickies.storing.ui.components

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class ReaderActionBarPresentationTest {
  @Test
  fun `reader action bar matches the library bottom bar action height`() {
    assertEquals(compactBottomBarMetrics.actionHeight, readerActionBarMetrics.actionHeight)
    assertEquals(54.dp, readerActionBarMetrics.actionHeight)
  }

  @Test
  fun `reader dock exposes exactly four equal-width actions`() {
    val source = File(System.getProperty("user.dir") ?: error("缺少工作目录"))
      .resolve("src/main/java/com/idickies/storing/ui/components/ReaderActionBar.kt")
      .readText()

    assertEquals(4, Regex("CompactBottomBarItem\\(").findAll(source).count())
    assertEquals(4, Regex("Modifier\\.weight\\(1f\\)").findAll(source).count())
    assertTrue(source.contains("label = \"原文\""))
    assertTrue(source.contains("label = \"分享\""))
  }

  @Test
  fun `deep analysis action is no longer duplicated in the reader dock`() {
    val source = File(System.getProperty("user.dir") ?: error("缺少工作目录"))
      .resolve("src/main/java/com/idickies/storing/ui/components/ReaderActionBar.kt")
      .readText()

    assertFalse(source.contains("deepAnalysisLabel"))
    assertFalse(source.contains("onDeepAnalysis"))
    assertFalse(source.contains("deepAnalysisStatus"))
  }
}
