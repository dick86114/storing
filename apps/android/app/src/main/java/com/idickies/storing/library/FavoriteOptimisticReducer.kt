package com.idickies.storing.library

/**
 * 收藏动作的纯函数归约器：点击瞬间乐观翻转，成功以服务端结果校准，失败完整回滚。
 *
 * 之所以抽成纯函数，是为了在无 Android / 网络环境下验证「绝不静默失败」这一核心不变量。
 */
object FavoriteOptimisticReducer {
  fun isPending(state: LibraryUiState, articleId: Int): Boolean = articleId in state.togglingFavoriteIds

  /** 点击瞬间：详情与列表星标立即翻转，并给出轻量提示；同一篇文章请求落地前忽略连点。 */
  fun begin(state: LibraryUiState, articleId: Int, favorited: Boolean): LibraryUiState {
    if (isPending(state, articleId)) return state
    return state.copy(
      detail = state.detail.withFavorite(articleId, favorited),
      articles = state.articles.mapFavorite(articleId, favorited),
      togglingFavoriteIds = state.togglingFavoriteIds + articleId,
      favoriteMessage = favoriteMessage(favorited),
    )
  }

  /** 成功：用服务端返回值校准；取消收藏时若正处于收藏 Tab，则同步移出列表。 */
  fun succeed(state: LibraryUiState, articleId: Int, favorited: Boolean): LibraryUiState {
    val cards = state.articles.mapFavorite(articleId, favorited)
      .let { list ->
        if (!favorited && state.view == LibraryView.Favorites) list.filterNot { it.id == articleId } else list
      }
    return state.copy(
      detail = state.detail.withFavorite(articleId, favorited),
      articles = cards,
      togglingFavoriteIds = state.togglingFavoriteIds - articleId,
      favoriteMessage = favoriteMessage(favorited),
    )
  }

  /** 失败：恢复点击前状态并明确告知原因，绝不静默吞异常。 */
  fun fail(
    state: LibraryUiState,
    articleId: Int,
    originalFavorited: Boolean,
    errorMessage: String?,
    offline: Boolean,
  ): LibraryUiState = state.copy(
    detail = state.detail.withFavorite(articleId, originalFavorited),
    articles = state.articles.mapFavorite(articleId, originalFavorited),
    togglingFavoriteIds = state.togglingFavoriteIds - articleId,
    favoriteMessage = failureMessage(errorMessage, offline),
  )

  fun clearMessage(state: LibraryUiState): LibraryUiState = state.copy(favoriteMessage = null)

  fun favoriteMessage(favorited: Boolean): String = if (favorited) "已收藏" else "已取消收藏"

  fun failureMessage(errorMessage: String?, offline: Boolean): String {
    if (offline) return "离线状态下暂无法同步收藏"
    val detail = errorMessage?.trim()?.takeIf { it.isNotEmpty() }
    return "收藏失败：${detail ?: "网络异常或登录态失效"}"
  }

  private fun ArticleDetail?.withFavorite(articleId: Int, favorited: Boolean): ArticleDetail? =
    this?.let { if (it.id == articleId) it.copy(isFavorited = favorited) else it }

  private fun List<ArticleCard>.mapFavorite(articleId: Int, favorited: Boolean): List<ArticleCard> =
    map { if (it.id == articleId) it.copy(isFavorited = favorited) else it }
}
