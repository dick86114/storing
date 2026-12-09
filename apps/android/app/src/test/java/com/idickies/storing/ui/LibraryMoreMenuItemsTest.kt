package com.idickies.storing.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class LibraryMoreMenuVersionTrailingTest {
  @Test
  fun `资料库更多菜单固定为 采集任务 设置 检查更新 关于 四项`() {
    val items = libraryMoreMenuItems(activeJobCount = 0).map { it.item }

    assertEquals(
      listOf(
        LibraryMoreMenuItem.Tasks,
        LibraryMoreMenuItem.Settings,
        LibraryMoreMenuItem.Update,
        LibraryMoreMenuItem.About,
      ),
      items,
    )
  }

  @Test
  fun `仅在采集任务上有进行中角标`() {
    val rows = libraryMoreMenuItems(activeJobCount = 3)

    assertTrue(rows.first { it.item == LibraryMoreMenuItem.Tasks }.showsActiveJobBadge)
    assertTrue(rows.filter { it.item != LibraryMoreMenuItem.Tasks }.none { it.showsActiveJobBadge })
  }

  @Test
  fun `检查更新右侧传入当前版本号作为 trailing 文案`() {
    val source = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")

    assertTrue(source.contains("LibraryMoreMenuItem.Update -> QiankunjieMenuItem("))
    assertTrue(source.contains("\"v${'$'}{BuildConfig.VERSION_NAME}\""))
  }

  @Test
  fun `更多菜单只在检查更新前保留一条分组分隔线`() {
    val source = read("src/main/java/com/idickies/storing/ui/LibraryScreen.kt")

    assertTrue(source.contains("if (row.item == LibraryMoreMenuItem.Update) QiankunjieMenuDivider()"))
  }

  private fun read(path: String): String =
    File(System.getProperty("user.dir") ?: error("缺少工作目录")).resolve(path).readText()
}
