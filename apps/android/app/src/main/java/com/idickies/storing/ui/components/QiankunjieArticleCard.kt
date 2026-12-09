package com.idickies.storing.ui.components

import com.idickies.storing.R
import com.idickies.storing.library.ArticleCard
import com.idickies.storing.library.dedupeArticleMeta
import com.idickies.storing.library.formatChineseArticleDate
import com.idickies.storing.ui.theme.QiankunjieRadius
import com.idickies.storing.ui.theme.QiankunjieTheme

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Inventory2
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material.icons.outlined.Sync
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.vectorResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import android.net.Uri

data class ArticleCardLayout(
  val coverAspectRatio: Float,
  val cardCornerRadius: Dp,
  val coverCornerRadius: Dp,
  val contentPadding: Dp,
)

internal data class ArticleCardSurfaceTokens(
  val surfaceAlpha: Float,
  val borderAlpha: Float,
  val shadowElevation: Dp,
)

internal fun articleCardSurfaceTokens(isDark: Boolean): ArticleCardSurfaceTokens = if (isDark) {
  ArticleCardSurfaceTokens(surfaceAlpha = 0.98f, borderAlpha = 0.55f, shadowElevation = 2.dp)
} else {
  ArticleCardSurfaceTokens(surfaceAlpha = 1f, borderAlpha = 0.52f, shadowElevation = 8.dp)
}

/** 卡片保持高清晰可读底，只留发丝描边与极轻投影；禁止做成半透玻璃片。 */
@Composable
private fun Modifier.articleCardSurface(
  shape: Shape,
  tokens: ArticleCardSurfaceTokens,
  highlighted: Boolean = false,
): Modifier {
  val palette = QiankunjieTheme.palette
  return this
    .shadow(
      elevation = tokens.shadowElevation,
      shape = shape,
      clip = false,
      ambientColor = Color.Black.copy(alpha = if (palette.isDark) 0.10f else 0.06f),
      spotColor = Color.Black.copy(alpha = if (palette.isDark) 0.18f else 0.10f),
    )
    .clip(shape)
    .background(palette.elevatedSurface.copy(alpha = tokens.surfaceAlpha), shape)
    .border(1.dp, if (highlighted) palette.accentBorder else palette.hairline, shape)
}

/** 大卡片：2.35:1 封面在上，标题 / 单行摘要 / 元信息在下。 */
val articleCardLayout = ArticleCardLayout(
  coverAspectRatio = 2.35f,
  cardCornerRadius = 13.dp,
  coverCornerRadius = 13.dp,
  contentPadding = 12.dp,
)

private val CompactThumbnailSize = 58.dp
private val UnreadSlotWidth = 8.dp

/** Article card state markers share one order across every list presentation. */
internal enum class ArticleCardStatusMarker { Favorite, Archived, Published }

internal fun articleCardStatusMarkers(
  isFavorited: Boolean,
  isArchived: Boolean,
  isPublished: Boolean,
): List<ArticleCardStatusMarker> = buildList {
  if (isFavorited) add(ArticleCardStatusMarker.Favorite)
  if (isArchived) add(ArticleCardStatusMarker.Archived)
  if (isPublished) add(ArticleCardStatusMarker.Published)
}

private data class ArticleCardPressMotion(
  val interactionSource: MutableInteractionSource,
  val scale: Float,
)

@Composable
private fun rememberArticleCardPressMotion(): ArticleCardPressMotion {
  val interactionSource = remember { MutableInteractionSource() }
  val pressed by interactionSource.collectIsPressedAsState()
  val scale by animateFloatAsState(
    targetValue = if (pressed) 0.965f else 1f,
    animationSpec = spring(stiffness = 740f),
    label = "articleCardPressScale",
  )
  return ArticleCardPressMotion(interactionSource, scale)
}

private val gridArticleCardLayout = ArticleCardLayout(
  coverAspectRatio = 1.36f,
  cardCornerRadius = QiankunjieRadius.Card,
  coverCornerRadius = QiankunjieRadius.Card,
  contentPadding = 12.dp,
)

/** 文章卡片：封面图在上，标题/摘要/标签在下。 */
@Composable
fun QiankunjieArticleCard(
  article: ArticleCard,
  onOpen: (Int) -> Unit,
  onLongPress: (ArticleCard) -> Unit = {},
  selectionEnabled: Boolean = false,
  selected: Boolean = false,
  highlighted: Boolean = false,
  onSelectionChange: (Int) -> Unit = {},
  modifier: Modifier = Modifier,
) {
  val palette = QiankunjieTheme.palette
  val cardShape = RoundedCornerShape(articleCardLayout.cardCornerRadius)
  val pressMotion = rememberArticleCardPressMotion()
  val surfaceTokens = articleCardSurfaceTokens(palette.isDark)
  val cardModifier = modifier
    .fillMaxWidth()
    .scale(pressMotion.scale)
    .articleCardSurface(cardShape, surfaceTokens, highlighted = highlighted)

  Card(
    modifier = cardModifier
      .clip(cardShape)
      .combinedClickable(
        interactionSource = pressMotion.interactionSource,
        indication = null,
        onClick = { if (selectionEnabled) onSelectionChange(article.id) else onOpen(article.id) },
        onLongClick = { onLongPress(article) },
      ),
    colors = CardDefaults.cardColors(containerColor = Color.Transparent),
    elevation = CardDefaults.cardElevation(defaultElevation = 0.dp),
    shape = cardShape,
  ) {
    Column {
      if (article.hasCoverImage) {
        ArticleThumbnail(
          article = article,
          modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(articleCardLayout.coverAspectRatio),
          shape = RoundedCornerShape(
            topStart = articleCardLayout.coverCornerRadius,
            topEnd = articleCardLayout.coverCornerRadius,
          ),
        )
        Box(modifier = Modifier.fillMaxWidth().height(1.dp).background(palette.hairline))
      }
      Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
        if (selectionEnabled) {
          SelectionMark(selected = selected, onClick = { onSelectionChange(article.id) })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.Top) {
          if (article.showsUnreadDot) {
            Box(
              modifier = Modifier.padding(top = 5.dp).size(9.dp),
              contentAlignment = Alignment.Center,
            ) {
              Box(Modifier.size(9.dp).background(palette.accentSoftPill, CircleShape))
              Box(Modifier.size(5.5.dp).background(palette.accentGold, CircleShape))
            }
          }
          Text(
            article.displayTitle,
            modifier = Modifier.weight(1f),
            style = MaterialTheme.typography.bodyMedium,
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
            color = palette.inkPrimary,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
          )
        }
        article.aiSummary?.takeIf { it.isNotBlank() }?.let { summary ->
          Text(
            summary,
            style = MaterialTheme.typography.bodySmall,
            fontSize = 11.5.sp,
            color = palette.inkMuted,
            modifier = Modifier.padding(top = 3.dp),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
          )
        }
        Column(modifier = Modifier.padding(top = 4.dp)) {
          ArticleMetadata(article, compact = false)
        }
      }
    }
  }
}

/** 双列布局：封面、来源、标题与单个标签的紧凑卡片。 */
@Composable
fun QiankunjieGridArticleCard(
  article: ArticleCard,
  onOpen: (Int) -> Unit,
  onLongPress: (ArticleCard) -> Unit = {},
  selectionEnabled: Boolean = false,
  selected: Boolean = false,
  onSelectionChange: (Int) -> Unit = {},
  modifier: Modifier = Modifier,
) {
  val palette = QiankunjieTheme.palette
  val pressMotion = rememberArticleCardPressMotion()
  val cardShape = RoundedCornerShape(gridArticleCardLayout.cardCornerRadius)
  val surfaceTokens = articleCardSurfaceTokens(palette.isDark)
  Card(
    modifier = modifier
      .fillMaxWidth()
      .scale(pressMotion.scale)
      .articleCardSurface(cardShape, surfaceTokens)
      .combinedClickable(
        interactionSource = pressMotion.interactionSource,
        indication = null,
        onClick = { if (selectionEnabled) onSelectionChange(article.id) else onOpen(article.id) },
        onLongClick = { onLongPress(article) },
      ),
    colors = CardDefaults.cardColors(containerColor = Color.Transparent),
    elevation = CardDefaults.cardElevation(defaultElevation = 0.dp),
    shape = cardShape,
  ) {
    Column {
      ArticleThumbnail(
        article = article,
        modifier = Modifier.fillMaxWidth().aspectRatio(gridArticleCardLayout.coverAspectRatio),
        shape = RoundedCornerShape(
          topStart = gridArticleCardLayout.coverCornerRadius,
          topEnd = gridArticleCardLayout.coverCornerRadius,
        ),
      )
      Column(
        modifier = Modifier.padding(gridArticleCardLayout.contentPadding),
        verticalArrangement = Arrangement.spacedBy(6.dp),
      ) {
        if (selectionEnabled) {
          SelectionMark(selected = selected, onClick = { onSelectionChange(article.id) })
        }
        ArticleMetadata(article)
        Text(
          article.displayTitle,
          style = MaterialTheme.typography.titleSmall,
          fontWeight = FontWeight.SemiBold,
          color = palette.inkPrimary,
          maxLines = 3,
          overflow = TextOverflow.Ellipsis,
        )
        article.aiTags.firstOrNull()?.takeIf { it.isNotBlank() }?.let { TagPill(text = it) }
      }
    }
  }
}

/** 紧凑行：V1 扁平列表项，仅当前选中的一行显示卡片底与金青左线。 */
@Composable
fun QiankunjieCompactArticleRow(
  article: ArticleCard,
  onOpen: (Int) -> Unit,
  onLongPress: (ArticleCard) -> Unit = {},
  selectionEnabled: Boolean = false,
  selected: Boolean = false,
  highlighted: Boolean = false,
  onSelectionChange: (Int) -> Unit = {},
  modifier: Modifier = Modifier,
) {
  val palette = QiankunjieTheme.palette
  val pressMotion = rememberArticleCardPressMotion()
  val shape = RoundedCornerShape(11.dp)
  Box(
    modifier = modifier
      .fillMaxWidth()
      .scale(pressMotion.scale)
      .clip(shape)
      .background(if (highlighted) palette.elevatedSurface else Color.Transparent)
      .let { base ->
        if (highlighted) base.border(1.dp, palette.accentBorder, shape) else base
      }
      .combinedClickable(
        interactionSource = pressMotion.interactionSource,
        indication = null,
        onClick = { if (selectionEnabled) onSelectionChange(article.id) else onOpen(article.id) },
        onLongClick = { onLongPress(article) },
      ),
  ) {
    if (highlighted) {
      Box(modifier = Modifier.matchParentSize()) {
        Box(
          modifier = Modifier
            .align(Alignment.CenterStart)
            .padding(start = 4.dp, top = 9.dp, bottom = 9.dp)
            .width(2.5.dp)
            .fillMaxHeight()
            .background(
              androidx.compose.ui.graphics.Brush.verticalGradient(listOf(palette.accentGold, palette.accentJade)),
              RoundedCornerShape(99.dp),
            ),
        )
      }
    }
    Row(
      modifier = Modifier.padding(start = 6.dp, end = 9.dp, top = 9.dp, bottom = 9.dp),
      horizontalArrangement = Arrangement.spacedBy(8.dp),
      verticalAlignment = Alignment.Top,
    ) {
      UnreadSlot(article)
      Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        if (selectionEnabled) {
          SelectionMark(selected = selected, onClick = { onSelectionChange(article.id) })
        }
        Text(
          article.displayTitle,
          style = MaterialTheme.typography.bodyMedium,
          fontSize = 13.5.sp,
          lineHeight = 18.sp,
          fontWeight = FontWeight.SemiBold,
          color = palette.inkPrimary,
          maxLines = 2,
          overflow = TextOverflow.Ellipsis,
        )
        article.aiSummary?.takeIf { it.isNotBlank() }?.let { summary ->
          Text(
            summary,
            style = MaterialTheme.typography.bodySmall,
            fontSize = 11.5.sp,
            color = palette.inkMuted,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
          )
        }
        ArticleMetadata(article)
      }
      if (article.hasCoverImage) {
        ArticleThumbnail(
          article = article,
          modifier = Modifier.size(CompactThumbnailSize),
          shape = RoundedCornerShape(9.dp),
        )
      }
    }
  }
}

@Composable
private fun UnreadSlot(article: ArticleCard) {
  val palette = QiankunjieTheme.palette
  Box(
    modifier = Modifier.width(UnreadSlotWidth).padding(top = 6.dp),
    contentAlignment = Alignment.TopCenter,
  ) {
    if (article.showsUnreadDot) {
      Box(modifier = Modifier.size(9.dp), contentAlignment = Alignment.Center) {
        Box(Modifier.size(9.dp).background(palette.accentSoftPill, CircleShape))
        Box(Modifier.size(5.5.dp).background(palette.accentGold, CircleShape))
      }
    }
  }
}

/** 列表元信息：微信矢量标 + 作者 + 中文日期 + 右侧 ✦ 已解析。 */
@Composable
private fun ArticleMetadata(article: ArticleCard, compact: Boolean = true) {
  val palette = QiankunjieTheme.palette
  val date = formatChineseArticleDate(article.publishTime ?: article.createdAt)
  val person = dedupeArticleMeta(listOf(article.author, article.source)).firstOrNull().orEmpty()
  Row(
    modifier = Modifier.fillMaxWidth(),
    horizontalArrangement = Arrangement.spacedBy(5.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    if (!article.source.isNullOrBlank()) {
      ArticleSourceIdentityIcon(
        source = article.source,
        originalUrl = article.originalUrl,
        tint = palette.inkMuted,
        size = 11.dp,
      )
    }
    if (person.isNotBlank()) {
      Text(
        person,
        style = MaterialTheme.typography.labelSmall,
        fontSize = 10.5.sp,
        color = palette.inkMuted,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
      )
    }
    date?.let {
      Text("·", style = MaterialTheme.typography.labelSmall, fontSize = 10.5.sp, color = palette.inkMuted)
      Text(
        it,
        style = MaterialTheme.typography.labelSmall,
        fontSize = 10.5.sp,
        color = palette.inkMuted,
        maxLines = 1,
      )
    }
    Spacer(Modifier.weight(1f))
    if (article.deepAnalysis?.status == "succeeded") {
      Text(
        "✦ 已解析",
        style = MaterialTheme.typography.labelSmall,
        fontSize = 10.5.sp,
        fontWeight = FontWeight.SemiBold,
        color = palette.accentText,
        maxLines = 1,
      )
    }
    if (!compact && article.deepAnalysis?.status == "failed") {
      Icon(
        Icons.Outlined.ErrorOutline,
        contentDescription = "深度解析失败",
        modifier = Modifier.size(11.dp),
        tint = palette.semanticError,
      )
    }
  }
}

@Composable
private fun SelectionMark(selected: Boolean, onClick: () -> Unit) {
  val palette = QiankunjieTheme.palette
  Surface(
    modifier = Modifier.clickable(onClick = onClick),
    color = if (selected) palette.accentFill else palette.subtleFill,
    shape = CircleShape,
  ) {
    Box(modifier = Modifier.size(20.dp), contentAlignment = Alignment.Center) {
      if (selected) {
        Text("✓", color = palette.onAccentGold, style = MaterialTheme.typography.labelMedium)
      }
    }
  }
}

@Composable
private fun TagPill(text: String) {
  val palette = QiankunjieTheme.palette
  Box(
    modifier = Modifier
      .clip(RoundedCornerShape(99.dp))
      .background(palette.accentSoftPill)
      .border(0.6.dp, palette.accentBorder, RoundedCornerShape(99.dp))
      .padding(horizontal = 9.dp, vertical = 3.dp),
    contentAlignment = Alignment.Center,
  ) {
    Text(
      text,
      style = MaterialTheme.typography.labelMedium,
      color = palette.accentText,
      maxLines = 1,
    )
  }
}

private val ArticleCard.hasCoverImage: Boolean
  get() {
    val value = coverImage?.trim().orEmpty()
    return value.startsWith("http://") || value.startsWith("https://") || value.startsWith("android.resource://")
  }

@Composable
private fun localDrawableId(url: String, context: android.content.Context): Int {
  val uri = Uri.parse(url)
  val segments = uri.pathSegments
  val name = segments.lastOrNull() ?: return 0
  val type = segments.dropLast(1).lastOrNull() ?: "drawable"
  val authority = uri.authority
  val direct = if (authority != null) context.resources.getIdentifier(name, type, authority) else 0
  return direct.takeIf { it != 0 } ?: context.resources.getIdentifier(name, type, context.packageName)
}

@Composable
private fun ArticleThumbnail(article: ArticleCard, modifier: Modifier, shape: Shape) {
  val palette = QiankunjieTheme.palette
  val context = LocalContext.current
  val localId = article.coverImage?.trim()
    ?.takeIf { it.startsWith("android.resource://") }
    ?.let { localDrawableId(it, context) } ?: 0
  val imageUrl = article.coverImage?.trim()?.takeIf {
    it.startsWith("https://") || it.startsWith("http://") || it.startsWith("android.resource://")
  }
  Box(
    modifier = modifier.clip(shape).background(palette.subtleFill),
    contentAlignment = Alignment.Center,
  ) {
    if (localId != 0) {
      Image(
        painter = painterResource(localId),
        contentDescription = "${article.displayTitle} 的封面图",
        contentScale = ContentScale.Crop,
        modifier = Modifier.fillMaxSize(),
      )
    } else if (imageUrl == null) {
      Icon(
        imageVector = Icons.Outlined.AutoStories,
        contentDescription = "文章视觉占位",
        tint = palette.inkMuted.copy(alpha = 0.55f),
        modifier = Modifier.size(26.dp),
      )
    } else {
      AsyncImage(
        model = imageUrl,
        contentDescription = "${article.displayTitle} 的封面图",
        contentScale = ContentScale.Crop,
        modifier = Modifier.fillMaxSize(),
      )
    }
  }
}
