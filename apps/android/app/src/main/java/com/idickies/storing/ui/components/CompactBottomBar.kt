package com.idickies.storing.ui.components

import com.idickies.storing.ui.theme.QiankunjieRadius
import com.idickies.storing.ui.theme.QiankunjieTheme

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.lerp
import androidx.compose.ui.unit.sp

/* V1 悬浮胶囊底栏：左右留白、54dp 高、22dp 圆角，FAB 与胶囊并列。
 * 下滑时通过 collapseFraction 连续收小：54→40dp、外边距 14→30dp、文字渐隐。 */

data class CompactBottomBarMetrics(
  val actionHeight: Dp,
  val verticalInset: Dp,
  val itemVerticalSpacing: Dp,
  val cornerRadius: Dp,
  val contentVerticalOffset: Dp,
  val bottomPadding: Dp = 6.dp,
  val collapsedActionHeight: Dp = 40.dp,
  val collapsedCornerRadius: Dp = 20.dp,
  val expandedHorizontalPadding: Dp = 14.dp,
  val collapsedHorizontalPadding: Dp = 30.dp,
) {
  val totalHeight: Dp get() = actionHeight + (verticalInset * 2)
}

val compactBottomBarMetrics = CompactBottomBarMetrics(
  actionHeight = 54.dp,
  verticalInset = 0.dp,
  itemVerticalSpacing = 2.dp,
  cornerRadius = QiankunjieRadius.Sheet,
  contentVerticalOffset = 0.dp,
)

/** 由 [QiankunjieCompactBottomBar] 提供，供内部条目共享同一条收小动画曲线。 */
val LocalBottomBarCollapseFraction = compositionLocalOf { 0f }

data class CompactBottomBarItemMetrics(
  val itemVerticalSpacing: Dp,
  val contentVerticalOffset: Dp,
  val shadowElevation: Dp,
  val showsSelectionContainer: Boolean,
)

data class CompactBottomBarBadgeMetrics(
  val size: Dp,
  val fontSize: androidx.compose.ui.unit.TextUnit,
  val lineHeight: androidx.compose.ui.unit.TextUnit,
  val includeFontPadding: Boolean,
)

data class CompactBottomBarLabelMetrics(
  val fontSize: androidx.compose.ui.unit.TextUnit,
  val lineHeight: androidx.compose.ui.unit.TextUnit,
  val containerHeight: Dp,
  val includeFontPadding: Boolean,
)

/** 展开态标签容器必须完整包住行高，避免 10.sp 中文的底部笔画被 clipToBounds 切掉。 */
val compactBottomBarLabelMetrics = CompactBottomBarLabelMetrics(
  fontSize = 10.sp,
  lineHeight = 13.sp,
  containerHeight = 14.dp,
  includeFontPadding = false,
)

val compactBottomBarBadgeMetrics = CompactBottomBarBadgeMetrics(
  size = 14.dp,
  fontSize = 8.5.sp,
  lineHeight = 13.sp,
  includeFontPadding = false,
)

fun compactBottomBarItemMetrics(isDark: Boolean): CompactBottomBarItemMetrics = CompactBottomBarItemMetrics(
  itemVerticalSpacing = compactBottomBarMetrics.itemVerticalSpacing,
  contentVerticalOffset = compactBottomBarMetrics.contentVerticalOffset,
  shadowElevation = 14.dp,
  showsSelectionContainer = true,
)

@Composable
fun QiankunjieCompactBottomBar(
  modifier: Modifier = Modifier,
  collapsed: Boolean = false,
  trailing: (@Composable () -> Unit)? = null,
  content: @Composable RowScope.() -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val collapseFraction by animateFloatAsState(
    targetValue = if (collapsed) 1f else 0f,
    animationSpec = spring(dampingRatio = 0.82f, stiffness = 420f),
    label = "bottomBarCollapse",
  )
  val barHeight = lerp(compactBottomBarMetrics.actionHeight, compactBottomBarMetrics.collapsedActionHeight, collapseFraction)
  val horizontalPadding = lerp(
    compactBottomBarMetrics.expandedHorizontalPadding,
    compactBottomBarMetrics.collapsedHorizontalPadding,
    collapseFraction,
  )
  val cornerRadius = lerp(compactBottomBarMetrics.cornerRadius, compactBottomBarMetrics.collapsedCornerRadius, collapseFraction)
  val fabScale = androidx.compose.ui.util.lerp(1f, 40f / 48f, collapseFraction)

  CompositionLocalProvider(LocalBottomBarCollapseFraction provides collapseFraction) {
    Row(
      modifier = modifier
        .fillMaxWidth()
        .windowInsetsPadding(WindowInsets.navigationBars)
        .padding(start = horizontalPadding, end = horizontalPadding, bottom = compactBottomBarMetrics.bottomPadding),
      horizontalArrangement = Arrangement.spacedBy(8.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Box(
        modifier = Modifier
          .weight(1f)
          .height(barHeight)
          // 显式消费胶囊区域内的触摸，避免事件穿透到底层原生 WebView。
          .pointerInput(Unit) { detectTapGestures { } }
          // 同色 scrim 垫在玻璃层下方，压住从底栏后方滚过的正文，保证图标与文案对比稳定。
          .background(
            color = palette.chromeBar.copy(alpha = liquidGlassChromeScrimAlpha),
            shape = RoundedCornerShape(cornerRadius),
          )
          .liquidGlass(
            shape = RoundedCornerShape(cornerRadius),
            role = LiquidGlassRole.Chrome,
          ),
      ) {
        Row(
          modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 4.dp, vertical = 4.dp),
          horizontalArrangement = Arrangement.SpaceEvenly,
          verticalAlignment = Alignment.CenterVertically,
        ) {
          content()
        }
      }
      trailing?.let {
        Box(modifier = Modifier.graphicsLayer { scaleX = fabScale; scaleY = fabScale }) {
          it()
        }
      }
    }
  }
}

@Composable
fun CompactBottomBarItem(
  label: String,
  icon: ImageVector,
  selected: Boolean,
  refreshing: Boolean = false,
  enabled: Boolean = true,
  badgeCount: Int? = null,
  hapticFeedback: Boolean = false,
  modifier: Modifier = Modifier,
  onClick: () -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val collapseFraction = LocalBottomBarCollapseFraction.current
  val contentColor = when {
    !enabled -> palette.inkMuted.copy(alpha = 0.38f)
    selected -> palette.accentText
    else -> palette.inkMuted
  }
  val iconScale by animateFloatAsState(
    targetValue = if (selected) 1.08f else 1f,
    animationSpec = spring(dampingRatio = 0.80f, stiffness = 950f),
    label = "bottomNavIconScale",
  )
  val labelAlpha by animateFloatAsState(
    targetValue = if (selected) 1f else 0.9f,
    animationSpec = spring(stiffness = 500f),
    label = "bottomNavLabelAlpha",
  )
  val interactionSource = remember { MutableInteractionSource() }
  val pressed by interactionSource.collectIsPressedAsState()
  val pressScale by animateFloatAsState(
    targetValue = if (pressed) 0.95f else 1f,
    animationSpec = spring(dampingRatio = 0.7f, stiffness = 800f),
    label = "bottomNavPressScale",
  )
  val haptic = LocalHapticFeedback.current
  val itemMetrics = compactBottomBarItemMetrics(palette.isDark)
  val refreshRotation: Float = if (selected && refreshing) {
    val refreshTransition = rememberInfiniteTransition(label = "bottomNavRefresh")
    refreshTransition.animateFloat(
      initialValue = 0f,
      targetValue = 360f,
      animationSpec = infiniteRepeatable(tween(720), RepeatMode.Restart),
      label = "bottomNavRefreshRotation",
    ).value
  } else {
    0f
  }
  val effectiveLabelAlpha = (labelAlpha * (1f - collapseFraction * 1.9f)).coerceIn(0f, 1f)
  val iconCollapseScale = androidx.compose.ui.util.lerp(1f, 0.96f, collapseFraction)
  Column(
    modifier = modifier
      .height(lerp(44.dp, 32.dp, collapseFraction))
      .graphicsLayer { scaleX = pressScale; scaleY = pressScale }
      .background(
        color = if (selected) palette.accentSoftPill else Color.Transparent,
        shape = RoundedCornerShape(17.dp),
      )
      .semantics {
        stateDescription = when {
          selected && refreshing -> "$label，正在刷新"
          selected -> "$label，已选中"
          else -> label
        }
      }
      .clickable(
        interactionSource = interactionSource,
        indication = null,
        enabled = enabled,
        role = Role.Tab,
        onClick = {
          if (hapticFeedback) haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
          onClick()
        },
      )
      .padding(horizontal = 2.dp, vertical = 4.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
    verticalArrangement = Arrangement.Center,
  ) {
    Box(contentAlignment = Alignment.TopEnd) {
      Icon(
        imageVector = icon,
        contentDescription = label,
        modifier = Modifier
          .size(18.dp)
          .graphicsLayer(
            scaleX = iconScale * iconCollapseScale,
            scaleY = iconScale * iconCollapseScale,
            rotationZ = refreshRotation,
          ),
        tint = contentColor,
      )
      if (badgeCount != null && badgeCount > 0) {
        Surface(
          color = palette.accentGold,
          contentColor = palette.onAccentGold,
          shape = CircleShape,
          modifier = Modifier.offset(x = 11.dp, y = (-9).dp),
        ) {
          Text(
            if (badgeCount > 99) "99+" else badgeCount.toString(),
            style = TextStyle(
              fontSize = compactBottomBarBadgeMetrics.fontSize,
              lineHeight = compactBottomBarBadgeMetrics.lineHeight,
              fontWeight = androidx.compose.ui.text.font.FontWeight.Bold,
              platformStyle = PlatformTextStyle(includeFontPadding = compactBottomBarBadgeMetrics.includeFontPadding),
            ),
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 4.dp),
          )
        }
      }
    }
    Box(
      modifier = Modifier
        .height(lerp(compactBottomBarLabelMetrics.containerHeight, 0.dp, collapseFraction))
        .clipToBounds(),
      contentAlignment = Alignment.TopCenter,
    ) {
      Text(
        if (selected && refreshing) "刷新中" else label,
        style = TextStyle(
          fontSize = compactBottomBarLabelMetrics.fontSize,
          lineHeight = compactBottomBarLabelMetrics.lineHeight,
          fontWeight = if (selected) androidx.compose.ui.text.font.FontWeight.SemiBold else androidx.compose.ui.text.font.FontWeight.Medium,
          platformStyle = PlatformTextStyle(includeFontPadding = compactBottomBarLabelMetrics.includeFontPadding),
        ),
        color = contentColor,
        modifier = Modifier.alpha(effectiveLabelAlpha),
        maxLines = 1,
      )
    }
  }
}
