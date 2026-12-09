package com.idickies.storing.library

import androidx.compose.runtime.Immutable
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Immutable
@Serializable
data class ArticleCategory(
  val id: Int,
  val name: String,
  val description: String? = null,
  @SerialName("includeExamples") val includeExamples: List<String> = emptyList(),
  @SerialName("excludeExamples") val excludeExamples: List<String> = emptyList(),
  val color: String? = null,
  @SerialName("sortOrder") val sortOrder: Int = 0,
  @SerialName("isActive") val isActive: Boolean = true,
  @SerialName("isSystem") val isSystem: Boolean = false,
)

@Serializable
data class CategoryMutationRequest(
  val name: String? = null,
  val description: String? = null,
  @SerialName("includeExamples") val includeExamples: List<String>? = null,
  @SerialName("excludeExamples") val excludeExamples: List<String>? = null,
  val color: String? = null,
  @SerialName("isActive") val isActive: Boolean? = null,
)

@Serializable
data class CategoryMutationResponse(val category: ArticleCategory)

internal fun quickCreateCategoryRequest(rawName: String): CategoryMutationRequest =
  CategoryMutationRequest(name = rawName.trim())

@Serializable
data class CategoryDeleteResponse(
  val ok: Boolean,
  @SerialName("movedArticleCount") val movedArticleCount: Int,
)

@Serializable
data class CategoryReorderRequest(@SerialName("categoryIds") val categoryIds: List<Int>)

@Serializable
data class CategoryMergeRequest(
  @SerialName("sourceCategoryId") val sourceCategoryId: Int,
  @SerialName("targetCategoryId") val targetCategoryId: Int,
)

@Serializable
data class CategoryMergeResponse(val ok: Boolean)

@Serializable
data class CategoryReorderResponse(val categories: List<ArticleCategory>)

@Serializable
data class CategoryOptimizeRequest(
  val name: String,
  val description: String? = null,
  @SerialName("includeExamples") val includeExamples: List<String> = emptyList(),
  @SerialName("excludeExamples") val excludeExamples: List<String> = emptyList(),
)

@Serializable
data class CategoryOptimizeDraft(
  val description: String? = null,
  @SerialName("includeExamples") val includeExamples: List<String> = emptyList(),
  @SerialName("excludeExamples") val excludeExamples: List<String> = emptyList(),
)

@Serializable
data class CategoryOptimizeResponse(val draft: CategoryOptimizeDraft)

@Serializable
data class ArticleCategoryResult(
  @SerialName("categoryId") val categoryId: Int,
  val confidence: Double? = null,
  val reason: String? = null,
  val source: String = "rule",
  @SerialName("reviewStatus") val reviewStatus: String = "pending",
  @SerialName("modelVersion") val modelVersion: String? = null,
)

@Serializable
data class DeepAnalysisSummary(
  @SerialName("hasDeepAnalysis") val hasDeepAnalysis: Boolean = false,
  val status: String = "not_generated",
  val version: Int? = null,
  @SerialName("generatedAt") val generatedAt: String? = null,
  val stale: Boolean = false,
  val errorCode: String? = null,
  @SerialName("errorMessage") val errorMessage: String? = null,
)

@Serializable
data class DeepAnalysisReport(
  @SerialName("executiveSummary") val executiveSummary: String = "",
  @SerialName("coreArguments") val coreArguments: List<DeepAnalysisArgument> = emptyList(),
  @SerialName("reasoningChain") val reasoningChain: List<String> = emptyList(),
  @SerialName("keyFacts") val keyFacts: List<DeepAnalysisFact> = emptyList(),
  @SerialName("viewpoints") val viewpoints: List<DeepAnalysisViewpoint> = emptyList(),
  val risks: List<String> = emptyList(),
  val actions: List<DeepAnalysisAction> = emptyList(),
  val questions: List<String> = emptyList(),
  @SerialName("readingPath") val readingPath: List<String> = emptyList(),
  @SerialName("aiWriting") val aiWriting: DeepAnalysisAiWriting? = null,
)

@Serializable
data class DeepAnalysisArgument(
  val claim: String,
  val evidence: String,
  val quoteAnchor: String? = null,
)

@Serializable
data class DeepAnalysisFact(
  val fact: String,
  val basis: String,
  val quoteAnchor: String? = null,
)

@Serializable
data class DeepAnalysisViewpoint(
  val stance: String,
  val summary: String,
  val reasoning: String,
)

@Serializable
data class DeepAnalysisAction(
  val action: String,
  val condition: String,
)

@Serializable
data class DeepAnalysisAiWriting(
  val score: Int = 0,
  val summary: String = "",
  val signals: List<DeepAnalysisAiWritingSignal> = emptyList(),
)

@Serializable
data class DeepAnalysisAiWritingSignal(
  val label: String,
  val detail: String,
  val leaning: String = "neutral",
)

@Serializable
data class DeepAnalysisReportRecord(
  val version: Int? = null,
  @SerialName("reportJson") val reportJson: DeepAnalysisReport? = null,
  @SerialName("reportMarkdown") val reportMarkdown: String? = null,
  @SerialName("providerSnapshot") val providerSnapshot: String? = null,
  @SerialName("modelSnapshot") val modelSnapshot: String? = null,
  @SerialName("promptTokens") val promptTokens: Int? = null,
  @SerialName("completionTokens") val completionTokens: Int? = null,
  @SerialName("totalTokens") val totalTokens: Int? = null,
  @SerialName("contentTruncated") val contentTruncated: Boolean = false,
  val attempts: Int? = null,
  @SerialName("durationMs") val durationMs: Int? = null,
  val generatedAt: String? = null,
)

@Serializable
data class DeepAnalysisResponse(
  val report: DeepAnalysisReportRecord? = null,
  val summary: DeepAnalysisSummary? = null,
) {
  val currentReport: DeepAnalysisReport?
    get() = report?.reportJson
}

@Serializable
data class DeepAnalysisVersionsResponse(
  val versions: List<DeepAnalysisVersion> = emptyList(),
)

@Serializable
data class DeepAnalysisVersion(
  val id: Int,
  val version: Int,
  val status: String,
  val isCurrent: Boolean = false,
  val generatedAt: String? = null,
)

@Serializable
data class UserNotification(
  val id: Int,
  @SerialName("articleId") val articleId: Int? = null,
  val type: String,
  val title: String,
  val body: String,
  @SerialName("reportVersion") val reportVersion: Int? = null,
  @SerialName("readAt") val readAt: String? = null,
  val createdAt: String,
)

@Serializable
data class UserNotificationsResponse(
  val notifications: List<UserNotification> = emptyList(),
  val unreadCount: Int = 0,
)

@Serializable
@Immutable
data class ArticleCard(
  val id: Int,
  val title: String? = null,
  val author: String? = null,
  val source: String? = null,
  @SerialName("originalUrl") val originalUrl: String? = null,
  @SerialName("publicId") val publicId: String? = null,
  @SerialName("coverImage") val coverImage: String? = null,
  @SerialName("createdAt") val createdAt: String? = null,
  @SerialName("publishTime") val publishTime: String? = null,
  @SerialName("readAt") val readAt: String? = null,
  @SerialName("isUnread") val isUnread: Boolean? = null,
  @SerialName("aiSummary") val aiSummary: String? = null,
  @SerialName("aiCategory") val aiCategory: String? = null,
  @SerialName("aiTags") val aiTags: List<String> = emptyList(),
  @SerialName("aiStatus") val aiStatus: String? = null,
  @SerialName("aiErrorCode") val aiErrorCode: String? = null,
  @SerialName("aiErrorMessage") val aiErrorMessage: String? = null,
  @SerialName("aiModel") val aiModel: String? = null,
  @SerialName("aiTotalTokens") val aiTotalTokens: Int? = null,
  val category: ArticleCategory? = null,
  @SerialName("categoryResult") val categoryResult: ArticleCategoryResult? = null,
  @SerialName("isFavorited") val isFavorited: Boolean = false,
  @SerialName("isArchived") val isArchived: Boolean = false,
  @SerialName("isPublished") val isPublished: Boolean = false,
  @SerialName("deepAnalysis") val deepAnalysis: DeepAnalysisSummary? = null,
) {
  val displayTitle: String get() = decodeHtmlEntities(title).trim().takeUnless { it.isEmpty() }
    ?: source?.trim().takeUnless { it.isNullOrEmpty() }
    ?: "未命名文章"

  /** 未读金点只在服务端明确给出未读状态时展示；列表左槽位始终保留。 */
  val showsUnreadDot: Boolean get() = isUnread == true
}

@Serializable
@Immutable
data class ArticleSource(
  val source: String,
  val count: Int,
  @SerialName("latestCreatedAt") val latestCreatedAt: String? = null,
)

@Serializable
@Immutable
data class ArticleTag(
  val tag: String,
  val count: Int,
)

@Serializable
data class ArchiveCategoriesResponse(
  val categories: List<ArticleCategory> = emptyList(),
  val counts: Map<String, Int> = emptyMap(),
)

@Serializable
data class ArticleListResponse(
  val articles: List<ArticleCard> = emptyList(),
  val total: Int = 0,
  val page: Int = 1,
  val perPage: Int = 20,
  val totalPages: Int = 0,
)

@Serializable
@Immutable
data class ArticleDetail(
  val id: Int,
  val title: String? = null,
  val author: String? = null,
  val source: String? = null,
  @SerialName("originalUrl") val originalUrl: String? = null,
  @SerialName("publicId") val publicId: String? = null,
  @SerialName("coverImage") val coverImage: String? = null,
  @SerialName("publishTime") val publishTime: String? = null,
  @SerialName("createdAt") val createdAt: String? = null,
  @SerialName("aiSummary") val aiSummary: String? = null,
  @SerialName("aiCategory") val aiCategory: String? = null,
  @SerialName("aiTags") val aiTags: List<String> = emptyList(),
  @SerialName("aiStatus") val aiStatus: String? = null,
  @SerialName("aiErrorCode") val aiErrorCode: String? = null,
  @SerialName("aiErrorMessage") val aiErrorMessage: String? = null,
  @SerialName("aiModel") val aiModel: String? = null,
  @SerialName("aiTotalTokens") val aiTotalTokens: Int? = null,
  val category: ArticleCategory? = null,
  @SerialName("categoryResult") val categoryResult: ArticleCategoryResult? = null,
  @SerialName("isFavorited") val isFavorited: Boolean = false,
  @SerialName("isArchived") val isArchived: Boolean = false,
  @SerialName("isPublished") val isPublished: Boolean = false,
  @SerialName("deepAnalysis") val deepAnalysis: DeepAnalysisSummary? = null,
  @SerialName("contentHtml") val contentHtml: String? = null,
  @SerialName("contentMd") val contentMd: String? = null,
) {
  val displayTitle: String get() = decodeHtmlEntities(title).trim().takeUnless { it.isEmpty() } ?: source.orEmpty().ifBlank { "未命名文章" }
}

@Serializable
data class ToggleFavoriteResponse(
  @SerialName("articleId") val articleId: Int,
  @SerialName("isFavorited") val isFavorited: Boolean,
)

@Serializable
data class ArchiveResponse(
  @SerialName("articleId") val articleId: Int,
  @SerialName("isArchived") val isArchived: Boolean,
  val category: ArticleCategory? = null,
)

@Serializable
data class ArticleArchiveRequest(
  @SerialName("categoryId") val categoryId: Int? = null,
)

@Serializable
data class ArticleCategoryAssignmentRequest(
  @SerialName("categoryId") val categoryId: Int,
)

@Serializable
data class ArticleUpdateTitleRequest(
  val title: String,
)

@Serializable
data class ArticleUpdateTitleResponse(
  @SerialName("articleId") val articleId: Int,
  val title: String,
)

@Serializable
data class ArticleCategoryAssignmentResponse(
  @SerialName("articleId") val articleId: Int,
  @SerialName("updatedCount") val updatedCount: Int,
)

@Serializable
data class ArticleBulkCategoryRequest(
  @SerialName("articleIds") val articleIds: List<Int>,
  @SerialName("categoryId") val categoryId: Int,
)

@Serializable
data class ArticleBulkCategoryResponse(
  @SerialName("updatedCount") val updatedCount: Int,
)

@Serializable
data class ArticleBulkClassifyRequest(
  @SerialName("articleIds") val articleIds: List<Int>,
)

@Serializable
data class ArticleBulkClassifySkipped(
  @SerialName("articleId") val articleId: Int,
  val code: String,
)

@Serializable
data class ArticleBulkClassifyResponse(
  @SerialName("classifiedArticleIds") val classifiedArticleIds: List<Int> = emptyList(),
  val skipped: List<ArticleBulkClassifySkipped> = emptyList(),
  val failed: List<ArticleBulkClassifyFailure> = emptyList(),
)

@Serializable
data class ArticleBulkClassifyFailure(
  @SerialName("articleId") val articleId: Int,
  val message: String,
)

@Serializable
data class ArticleBulkActionRequest(
  val action: BulkArticleAction,
  @SerialName("articleIds") val articleIds: List<Int>,
  @SerialName("categoryId") val categoryId: Int? = null,
)

@Serializable
data class ArticleBulkIssue(
  @SerialName("articleId") val articleId: Int,
  val code: String,
  val message: String? = null,
)

@Serializable
data class ArticlePublicationLink(
  @SerialName("articleId") val articleId: Int,
  @SerialName("publicUrl") val publicUrl: String,
)

@Serializable
data class ArticleBulkActionResult(
  @SerialName("requestedCount") val requestedCount: Int,
  @SerialName("succeededIds") val succeededIds: List<Int> = emptyList(),
  val skipped: List<ArticleBulkIssue> = emptyList(),
  val failed: List<ArticleBulkIssue> = emptyList(),
  val publications: List<ArticlePublicationLink> = emptyList(),
)

@Serializable
data class ArticleBulkAiRequest(
  @SerialName("articleIds") val articleIds: List<Int>,
  @SerialName("includeCategory") val includeCategory: Boolean,
  @SerialName("resetUserCategory") val resetUserCategory: Boolean = false,
)

@Serializable
data class ArticleBulkAiResult(
  @SerialName("requestedCount") val requestedCount: Int,
  @SerialName("queuedIds") val queuedIds: List<Int> = emptyList(),
  @SerialName("alreadyQueuedIds") val alreadyQueuedIds: List<Int> = emptyList(),
  val failed: List<ArticleBulkIssue> = emptyList(),
)

@Serializable
data class ArticleBulkExportRequest(
  @SerialName("articleIds") val articleIds: List<Int>,
  val format: String = "zip",
  @SerialName("includeAi") val includeAi: Boolean = true,
  @SerialName("organizeByCategory") val organizeByCategory: Boolean = true,
)

@Serializable
enum class ArticleBulkExportStatus {
  @SerialName("queued") Queued,
  @SerialName("running") Running,
  @SerialName("succeeded") Succeeded,
  @SerialName("failed") Failed,
}

@Serializable
data class ArticleBulkExportJob(
  val id: Int,
  val format: String,
  val status: ArticleBulkExportStatus,
  @SerialName("requestedCount") val requestedCount: Int,
  @SerialName("succeededCount") val succeededCount: Int = 0,
  @SerialName("failedCount") val failedCount: Int = 0,
  @SerialName("downloadUrl") val downloadUrl: String? = null,
  @SerialName("createdAt") val createdAt: String,
  @SerialName("finishedAt") val finishedAt: String? = null,
  @SerialName("expiresAt") val expiresAt: String? = null,
)

fun toggleArchiveBatchSelection(selected: Set<Int>, articleId: Int): Set<Int> =
  if (articleId in selected) selected - articleId else selected + articleId

@Serializable
data class ArticleClassifyRequest(
  @SerialName("overrideUserCategory") val overrideUserCategory: Boolean = true,
)

@Serializable
data class ArticleClassifyResponse(
  @SerialName("articleId") val articleId: Int,
  val ok: Boolean,
)


@Serializable
data class PublicArticleResponse(
  val article: ArticleDetail,
)


@Serializable
data class PublicationResponse(
  val article: ArticleDetail,
  @SerialName("publicUrl") val publicUrl: String? = null,
)


@Serializable
data class ArticleRefetchResponse(
  @SerialName("articleId") val articleId: Int,
  @SerialName("contentHtml") val contentHtml: Boolean = false,
  @SerialName("contentHtmlMobile") val contentHtmlMobile: Boolean = false,
  @SerialName("contentMd") val contentMd: Boolean = false,
  @SerialName("coverImage") val coverImage: String? = null,
)

@Serializable
data class ArticleRegenerateAiResponse(
  @SerialName("articleId") val articleId: Int,
  val ok: Boolean,
)
