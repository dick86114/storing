package com.idickies.storing.library

import com.idickies.storing.auth.SessionStore
import com.idickies.storing.database.ArticleCacheDao
import com.idickies.storing.database.toCached
import com.idickies.storing.network.ArticleApi
import com.idickies.storing.network.ArticleCounts
import com.idickies.storing.network.PermanentDeleteResponse
import com.idickies.storing.library.UserNotificationsResponse
import com.idickies.storing.util.cancellationSafeSuspendRunCatching
import javax.inject.Inject
import javax.inject.Singleton

data class ArticleListLoad(val response: ArticleListResponse, val fromCache: Boolean)

@Singleton
class ArticleRepository @Inject constructor(
  private val api: ArticleApi,
  private val sessionStore: SessionStore,
  private val cacheDao: ArticleCacheDao,
) {
  suspend fun list(
    view: LibraryView,
    page: Int = 1,
    sort: LibrarySort = LibrarySort.defaultFor(view),
    categories: List<String>? = null,
    categoryId: Int? = null,
    tags: List<String>? = null,
    order: String = "desc",
  ): ArticleListLoad {
    val userId = sessionStore.read()?.userId
    val canUseViewCache = sort == LibrarySort.defaultFor(view) && categories.isNullOrEmpty() && categoryId == null && tags.isNullOrEmpty() && order == "desc"
    // 快速切 Tab 导致的协程取消必须继续传播，不能误走 Room 回退查库。
    return cancellationSafeSuspendRunCatching { api.articles(view.apiValue, page, sort = sort.apiValue, order = order, categories = categories, categoryId = categoryId, tags = tags) }
      .onSuccess { response ->
        if (userId != null && page == 1 && canUseViewCache) {
          cacheDao.replace(userId, view.apiValue, response.articles.map { it.toCached(userId, view.apiValue) })
        }
      }
      .fold(
        onSuccess = { ArticleListLoad(it, fromCache = false) },
        onFailure = { error ->
          if (!canUseViewCache) throw error
          val cached = if (userId == null) emptyList() else cacheDao.cards(userId, view.apiValue).map { it.toArticleCard() }
          if (cached.isEmpty()) throw error
          ArticleListLoad(ArticleListResponse(articles = cached, total = cached.size, page = 1, perPage = cached.size, totalPages = 1), fromCache = true)
        },
      )
  }

  suspend fun search(query: String, page: Int = 1) = api.search(query, page)
  suspend fun sources() = api.sources()
  suspend fun categories(includeInactive: Boolean = false) = api.categories(includeInactive)
  suspend fun createCategory(request: CategoryMutationRequest) = api.createCategory(request)
  suspend fun updateCategory(id: Int, request: CategoryMutationRequest) = api.updateCategory(id, request)
  suspend fun deleteCategory(id: Int, targetCategoryId: Int) = api.deleteCategory(id, targetCategoryId)
  suspend fun reorderCategories(categoryIds: List<Int>) = api.reorderCategories(CategoryReorderRequest(categoryIds))
  suspend fun mergeCategories(sourceCategoryId: Int, targetCategoryId: Int) =
    api.mergeCategories(CategoryMergeRequest(sourceCategoryId, targetCategoryId))
  suspend fun optimizeCategoryDescription(request: CategoryOptimizeRequest) = api.optimizeCategoryDescription(request)
  suspend fun tags() = api.tags()
  suspend fun detail(id: Int, publicId: String? = null) =
    publicId?.let { api.publication(it).article } ?: api.article(id)
  suspend fun toggleFavorite(id: Int) = api.toggleFavorite(id)
  suspend fun toggleArchive(id: Int, archived: Boolean, categoryId: Int? = null) = if (archived) api.unarchive(id) else api.archive(id, ArticleArchiveRequest(categoryId))
  suspend fun moveToCategory(id: Int, categoryId: Int) = api.moveToCategory(id, ArticleCategoryAssignmentRequest(categoryId))
  suspend fun moveToCategory(articleIds: List<Int>, categoryId: Int): ArticleBulkActionResult =
    api.moveToCategoryBulk(ArticleBulkCategoryRequest(articleIds, categoryId))

  suspend fun bulkAction(action: BulkArticleAction, articleIds: List<Int>, categoryId: Int? = null): ArticleBulkActionResult =
    api.bulkAction(ArticleBulkActionRequest(action, articleIds, categoryId))
  suspend fun classify(id: Int) = api.classify(id)
  suspend fun classify(articleIds: List<Int>) = bulkRegenerateAi(articleIds, includeCategory = true)

  suspend fun bulkRegenerateAi(
    articleIds: List<Int>,
    includeCategory: Boolean,
    resetUserCategory: Boolean = false,
  ): ArticleBulkAiResult =
    api.bulkRegenerateAi(ArticleBulkAiRequest(articleIds, includeCategory, resetUserCategory))

  suspend fun createBulkExport(articleIds: List<Int>): ArticleBulkExportJob =
    api.createBulkExport(ArticleBulkExportRequest(articleIds))

  suspend fun bulkExport(jobId: Int): ArticleBulkExportJob = api.bulkExport(jobId)
  suspend fun togglePublication(id: Int, published: Boolean) = if (published) api.unpublish(id) else api.publish(id)
  suspend fun updateTitle(id: Int, title: String): ArticleUpdateTitleResponse = api.updateTitle(id, ArticleUpdateTitleRequest(title))
  suspend fun refetch(id: Int) = api.refetch(id)
  suspend fun regenerateAi(id: Int) = api.regenerateAi(id)
  suspend fun submitDeepAnalysis(id: Int) = api.submitDeepAnalysis(id)
  suspend fun deepAnalysis(id: Int) = api.deepAnalysis(id)
  suspend fun deleteDeepAnalysis(id: Int) = api.deleteDeepAnalysis(id)
  suspend fun deepAnalysisVersions(id: Int) = api.deepAnalysisVersions(id)
  suspend fun restoreDeepAnalysis(id: Int, version: Int) = api.restoreDeepAnalysis(id, version)
  suspend fun notifications(): UserNotificationsResponse = api.notifications()
  suspend fun delete(id: Int) = api.delete(id)
  suspend fun deletePermanent(id: Int): PermanentDeleteResponse = api.deletePermanent(id)
  suspend fun counts(): ArticleCounts = api.counts()
}

enum class LibraryView(val apiValue: String, val label: String, val shortLabel: String) {
  Inbox("inbox", "收件箱", "收件箱"),
  Favorites("favorites", "收藏", "收藏"),
  Archive("archive", "归档", "归档"),
  Published("published", "发布", "发布"),
}
