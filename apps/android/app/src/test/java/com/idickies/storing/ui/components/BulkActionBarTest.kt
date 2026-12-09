package com.idickies.storing.ui.components

import com.idickies.storing.library.ArticleBulkExportStatus
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class BulkActionBarTest {
  @Test
  fun `进行中的导出弹窗不可关闭 完成与失败弹窗必须可关闭`() {
    assertEquals(BulkExportDialogMode.Progress, bulkExportDialogMode(ArticleBulkExportStatus.Queued))
    assertEquals(BulkExportDialogMode.Progress, bulkExportDialogMode(ArticleBulkExportStatus.Running))
    assertEquals(BulkExportDialogMode.Succeeded, bulkExportDialogMode(ArticleBulkExportStatus.Succeeded))
    assertEquals(BulkExportDialogMode.Failed, bulkExportDialogMode(ArticleBulkExportStatus.Failed))

    assertFalse(isBulkExportDialogDismissible(BulkExportDialogMode.Progress))
    assertTrue(isBulkExportDialogDismissible(BulkExportDialogMode.Succeeded))
    assertTrue(isBulkExportDialogDismissible(BulkExportDialogMode.Failed))
  }

  @Test
  fun `完成与失败弹窗都绑定 onDismissExportJob 而不是空回调`() {
    val source = read("src/main/java/com/idickies/storing/ui/components/BulkActionBar.kt")

    assertTrue(source.contains("onDismissRequest = onDismissExportJob"))
    assertTrue(source.contains("TextButton(onClick = onDismissExportJob) { Text(\"知道了\") }"))
    assertTrue(source.contains("TextButton(onClick = onDismissExportJob) { Text(\"关闭\") }"))
    assertFalse(source.contains("onDismissRequest = {},\n        title = { Text(\"导出完成\") }"))
  }

  @Test
  fun `未进入多选时渲染 32dp 轻边框胶囊而不是裸 TextButton`() {
    val source = read("src/main/java/com/idickies/storing/ui/components/BulkActionBar.kt")

    assertTrue(source.contains(".height(32.dp)"))
    assertTrue(source.contains("RoundedCornerShape(7.dp)"))
    assertTrue(source.contains("palette.elevatedSurface"))
    // 非选择态的“批量操作”不再经 M3 TextButton 撑成 48dp。
    assertFalse(source.contains("TextButton(onClick = {\n      onEnter()"))
  }

  @Test
  fun `批量菜单收藏动作统一使用星形图标`() {
    val source = read("src/main/java/com/idickies/storing/ui/components/BulkActionBar.kt")

    assertTrue(source.contains("BulkToolbarAction.Favorite -> Icons.Outlined.StarBorder"))
    assertTrue(source.contains("BulkToolbarAction.Unfavorite -> Icons.Filled.Star"))
    assertFalse(source.contains("FavoriteBorder"))
    assertFalse(source.contains("icons.outlined.Favorite"))
  }

  private fun read(path: String): String =
    File(System.getProperty("user.dir") ?: error("缺少工作目录")).resolve(path).readText()
}
