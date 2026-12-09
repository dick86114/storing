package com.idickies.storing.library

import com.idickies.storing.network.ArticleCounts
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FavoriteOptimisticReducerTest {
  private fun state(view: LibraryView = LibraryView.Inbox, favorited: Boolean = false) = LibraryUiState(
    view = view,
    articles = listOf(
      ArticleCard(id = 1, title = "A", isFavorited = favorited),
      ArticleCard(id = 2, title = "B", isFavorited = false),
    ),
    detail = ArticleDetail(id = 1, title = "A", isFavorited = favorited),
  )

  @Test
  fun `begin flips detail and list immediately and marks the request pending`() {
    val next = FavoriteOptimisticReducer.begin(state(), articleId = 1, favorited = true)

    assertTrue(next.detail!!.isFavorited)
    assertTrue(next.articles.first { it.id == 1 }.isFavorited)
    assertTrue(next.togglingFavoriteIds.contains(1))
    assertEquals("已收藏", next.favoriteMessage)
  }

  @Test
  fun `duplicate tap while pending is ignored`() {
    val pending = FavoriteOptimisticReducer.begin(state(), articleId = 1, favorited = true)
    val duplicate = FavoriteOptimisticReducer.begin(pending, articleId = 1, favorited = false)

    assertTrue(duplicate.detail!!.isFavorited)
    assertEquals(pending, duplicate)
  }

  @Test
  fun `success calibrates to server value refreshes favorite list and clears pending`() {
    val pending = FavoriteOptimisticReducer.begin(state(view = LibraryView.Favorites, favorited = true), 1, favorited = false)
    val done = FavoriteOptimisticReducer.succeed(pending, articleId = 1, favorited = false)

    assertFalse(done.detail!!.isFavorited)
    assertFalse(done.togglingFavoriteIds.contains(1))
    assertTrue(done.articles.none { it.id == 1 })
    assertEquals("已取消收藏", done.favoriteMessage)
  }

  @Test
  fun `server result wins over the optimistic guess`() {
    val pending = FavoriteOptimisticReducer.begin(state(favorited = false), 1, favorited = true)
    val done = FavoriteOptimisticReducer.succeed(pending, articleId = 1, favorited = false)

    assertFalse(done.detail!!.isFavorited)
    assertFalse(done.articles.first { it.id == 1 }.isFavorited)
  }

  @Test
  fun `failure rolls back and reports the reason instead of swallowing it`() {
    val original = state(favorited = false)
    val pending = FavoriteOptimisticReducer.begin(original, 1, favorited = true)
    val failed = FavoriteOptimisticReducer.fail(pending, 1, originalFavorited = false, errorMessage = "timeout", offline = false)

    assertFalse(failed.detail!!.isFavorited)
    assertFalse(failed.articles.first { it.id == 1 }.isFavorited)
    assertFalse(failed.togglingFavoriteIds.contains(1))
    assertTrue(failed.favoriteMessage!!.contains("收藏失败"))
    assertTrue(failed.favoriteMessage!!.contains("timeout"))
  }

  @Test
  fun `offline failure keeps a dedicated message and clears feedback on demand`() {
    val original = state()
    val pending = FavoriteOptimisticReducer.begin(original, 1, favorited = true)
    val failed = FavoriteOptimisticReducer.fail(pending, 1, originalFavorited = false, errorMessage = null, offline = true)

    assertEquals("离线状态下暂无法同步收藏", failed.favoriteMessage)
    assertNull(FavoriteOptimisticReducer.clearMessage(failed).favoriteMessage)
  }
}
