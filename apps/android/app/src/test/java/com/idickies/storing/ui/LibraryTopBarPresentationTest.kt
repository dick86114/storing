package com.idickies.storing.ui

import com.idickies.storing.library.ArticleCategory
import com.idickies.storing.library.LibraryView
import com.idickies.storing.network.ArticleCounts
import com.idickies.storing.ui.theme.ThemeMode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryTopBarPresentationTest {
  @Test
  fun `library top bar puts collect search and more in the approved order`() {
    assertEquals(
      listOf(LibraryTopAction.Collect, LibraryTopAction.Search, LibraryTopAction.More),
      libraryTopBarPresentation.actions,
    )
  }

  @Test
  fun `top search presentation only shows the normal title while search is closed`() {
    assertFalse(libraryTopSearchPresentation(searchOpen = false).showsSearchField)
    assertTrue(libraryTopSearchPresentation(searchOpen = true).showsSearchField)
  }

  @Test
  fun `top bar subtitle shows the active view total outside search`() {
    val counts = ArticleCounts(inbox = 150, favorites = 12, archive = 34, published = 5)

    assertEquals(LibraryTopBarSubtitle("收件箱", 150), libraryTopBarSubtitle(LibraryView.Inbox, searchQuery = "", counts = counts))
    assertEquals(LibraryTopBarSubtitle("收藏", 12), libraryTopBarSubtitle(LibraryView.Favorites, searchQuery = "", counts = counts))
    assertEquals(LibraryTopBarSubtitle("归档", 34), libraryTopBarSubtitle(LibraryView.Archive, searchQuery = "", counts = counts))
    assertEquals(LibraryTopBarSubtitle("发布", 5), libraryTopBarSubtitle(LibraryView.Published, searchQuery = "", counts = counts))
  }

  @Test
  fun `top bar subtitle omits a zero record count`() {
    assertEquals(
      LibraryTopBarSubtitle("归档", null),
      libraryTopBarSubtitle(LibraryView.Archive, searchQuery = "", counts = ArticleCounts(archive = 0)),
    )
  }

  @Test
  fun `归档选中分类后标题显示分类名称和文章数`() {
    val category = ArticleCategory(id = 8, name = "产品设计")
    assertEquals(
      LibraryTopBarSubtitle("产品设计", 0),
      libraryTopBarSubtitle(
        view = LibraryView.Archive,
        searchQuery = "",
        counts = ArticleCounts(archive = 34),
        archiveCategory = category,
        archiveCategoryCount = 0,
      ),
    )
  }

  @Test
  fun `top bar subtitle hides the record count while showing search results`() {
    assertEquals(
      LibraryTopBarSubtitle("搜索结果", null),
      libraryTopBarSubtitle(LibraryView.Inbox, searchQuery = "compose", counts = ArticleCounts(inbox = 150)),
    )
  }

  @Test
  fun `more menu exposes each theme mode as an individual selectable entry`() {
    assertEquals(listOf(ThemeMode.System, ThemeMode.Dark, ThemeMode.Light), libraryTopBarPresentation.themeModes)
  }
}

class LibraryMoreMenuItemsTest {
  @Test
  fun `more menu keeps tasks settings update and about in order`() {
    assertEquals(
      listOf(
        LibraryMoreMenuItem.Tasks,
        LibraryMoreMenuItem.Settings,
        LibraryMoreMenuItem.Update,
        LibraryMoreMenuItem.About,
      ),
      libraryMoreMenuItems(activeJobCount = 0).map { it.item },
    )
  }

  @Test
  fun `layout and theme shortcuts are removed from the more menu`() {
    val labels = LibraryMoreMenuItem.entries.map(::libraryMoreMenuSectionLabel)
    assertFalse(labels.any { it.contains("列表布局") || it.contains("外观主题") || it.contains("系统设置") })
    assertEquals(listOf("采集任务", "设置", "检查更新", "关于"), labels)
  }

  @Test
  fun `active job badge only decorates the tasks entry`() {
    val idle = libraryMoreMenuItems(activeJobCount = 0)
    assertFalse(idle.any { it.showsActiveJobBadge })

    val busy = libraryMoreMenuItems(activeJobCount = 3)
    assertTrue(busy.single { it.item == LibraryMoreMenuItem.Tasks }.showsActiveJobBadge)
    assertFalse(busy.filterNot { it.item == LibraryMoreMenuItem.Tasks }.any { it.showsActiveJobBadge })
  }
}

class LibraryMoreMenuTypographyTest {
  @Test
  fun `settings update and about use their menu labels`() {
    assertEquals("设置", libraryMoreMenuSectionLabel(LibraryMoreMenuItem.Settings))
    assertEquals("检查更新", libraryMoreMenuSectionLabel(LibraryMoreMenuItem.Update))
    assertEquals("关于", libraryMoreMenuSectionLabel(LibraryMoreMenuItem.About))
  }
}
