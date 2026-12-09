package com.idickies.storing.ui

import com.idickies.storing.update.parseReleaseMarkdown
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppUpdateDialogTest {
  private val longNotes = listOf(
    "## v3.6.2",
    "- 收藏改为乐观更新，断网会明确回滚",
    "- 批量操作栏固定在顶栏下方",
    "- 返回键先退出批量操作",
    "## 体验",
    "- 底栏随滚动收小",
    "- 外链跳转前确认",
    "- 删除异步进度",
  )

  @Test
  fun `long release notes produce a scrollable middle region with a pinned primary action`() {
    val spec = AppUpdateDialogPresentation.spec(mandatory = false)
    val blocks = parseReleaseMarkdown(AppUpdateDialogPresentation.notesText(longNotes))

    assertTrue(spec.notesIndependentlyScrollable)
    assertTrue(spec.primaryActionPinned)
    assertEquals(0.80f, spec.maxHeightFraction, 0.001f)
    assertTrue("长日志必须拆成多段渲染", blocks.size > 4)
  }

  @Test
  fun `mandatory updates hide ignore and later while keeping the primary action`() {
    val mandatory = AppUpdateDialogPresentation.spec(mandatory = true)
    val optional = AppUpdateDialogPresentation.spec(mandatory = false)

    assertFalse(mandatory.showIgnore)
    assertFalse(mandatory.showLater)
    assertTrue(mandatory.primaryActionPinned)
    assertTrue(optional.showIgnore)
    assertTrue(optional.showLater)
  }

  @Test
  fun `version transition and blank notes fallback are readable`() {
    assertEquals("v0.7.0 → v0.8.0", AppUpdateDialogPresentation.versionTransition("0.7.0", "0.8.0"))
    assertEquals("此版本包含体验改进。", AppUpdateDialogPresentation.notesText(emptyList()))
  }
}
