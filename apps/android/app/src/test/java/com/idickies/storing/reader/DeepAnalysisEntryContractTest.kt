package com.idickies.storing.reader

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class DeepAnalysisEntryContractTest {
  private fun read(path: String): String =
    File(System.getProperty("user.dir") ?: error("缺少工作目录")).resolve(path).readText()

  @Test
  fun `reader switches to the inline report mode before loading remote data`() {
    val library = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")

    assertTrue(library.contains("readerMode = \"analysis\""))
    assertTrue(library.contains("onDeepAnalysis()"))
    assertTrue(library.contains("DeepAnalysisReportContent("))
    assertTrue(library.contains("standalone = false"))
    assertTrue(library.contains("loading = deepAnalysis.loading"))
    assertTrue(library.contains("errorMessage = deepAnalysis.errorMessage"))
  }

  @Test
  fun `reader deep report entry lives in the top mode switch instead of the bottom dock`() {
    val library = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")
    val actionBar = read("src/main/java/com/idickies/storing/ui/components/ReaderActionBar.kt")

    assertTrue(library.contains("ReaderModeSwitch("))
    assertTrue(library.contains("\"✦ 解析\""))
    assertTrue(library.contains("deepAnalysisStatus = currentDeepAnalysisStatus"))
    assertFalse(actionBar.contains("deepAnalysisLabel"))
    assertFalse(actionBar.contains("onDeepAnalysis"))
    assertEquals(4, Regex("""label = (\"|if)""").findAll(actionBar).count())
  }

  @Test
  fun `deep report action exposes generating spinner and failure color`() {
    val library = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")
    val card = read("src/main/java/com/idickies/storing/ui/components/QiankunjieArticleCard.kt")

    assertTrue(library.contains("val analysisGenerating = deepAnalysisStatus == \"queued\" || deepAnalysisStatus == \"running\""))
    assertTrue(library.contains("val analysisFailed = deepAnalysisStatus == \"failed\""))
    assertTrue(library.contains("if (generating) {"))
    assertTrue(library.contains("CircularProgressIndicator("))
    assertTrue(library.contains("failed -> palette.errorText"))
    assertTrue(library.contains("showDeepAnalysisFailure = true"))
    assertTrue(library.contains("重新生成"))
    assertTrue(card.contains("✦ 已解析"))
  }

  @Test
  fun `deep report sheet scrolls through every section`() {
    val sheet = read("src/main/java/com/idickies/storing/ui/DeepAnalysisReportContent.kt")

    assertTrue(sheet.contains("LazyColumn("))
    assertTrue(sheet.contains("FactsContent"))
    assertTrue(sheet.contains("ViewpointsContent"))
    assertTrue(sheet.contains("ReasoningContent"))
    assertTrue(sheet.contains("ActionsContent"))
    assertTrue(sheet.contains("QuestionsContent"))
    assertTrue(sheet.contains("ReportMetadataFooter"))
  }
}
