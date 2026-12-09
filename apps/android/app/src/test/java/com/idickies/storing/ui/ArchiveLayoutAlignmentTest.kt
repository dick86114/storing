package com.idickies.storing.ui

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class ArchiveLayoutAlignmentTest {
  @Test
  fun `归档页顶栏 分类条 工具栏 文章行与悬浮底栏共用 14dp 参考线`() {
    assertEquals(14.dp, libraryListHorizontalRail)
    assertEquals(28.dp, libraryCategoryChipHeight)
    assertEquals(32.dp, libraryArchiveControlMetrics.toolbarHeight)
  }

  @Test
  fun `资料库网格与悬浮底栏都使用 14dp 左右留白`() {
    val screen = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")
    val bottomBar = read("src/main/java/com/idickies/storing/ui/components/CompactBottomBar.kt")

    assertTrue(screen.contains("start = libraryListHorizontalRail"))
    assertTrue(screen.contains("end = libraryListHorizontalRail"))
    // v3.6.2：左右留白仍为 14dp 参考线，底栏整体下移后底部留白收为 6dp。
    assertTrue(bottomBar.contains("expandedHorizontalPadding: Dp = 14.dp"))
    assertTrue(bottomBar.contains("bottomPadding: Dp = 6.dp"))
  }

  @Test
  fun `紧凑行已读文章不再保留未读占位缩进`() {
    val card = read("src/main/java/com/idickies/storing/ui/components/QiankunjieArticleCard.kt")

    assertTrue(card.contains("start = if (highlighted) 10.dp else 0.dp"))
    assertTrue(!card.contains("UnreadSlot("))
    assertTrue(card.contains("article.showsUnreadDot"))
  }

  private fun read(path: String): String =
    File(System.getProperty("user.dir") ?: error("缺少工作目录")).resolve(path).readText()
}
