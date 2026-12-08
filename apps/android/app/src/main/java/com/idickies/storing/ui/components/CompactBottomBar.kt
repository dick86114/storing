package com.idickies.storing.ui.components

import com.idickies.storing.ui.theme.QiankunjieRadius
import com.idickies.storing.ui.theme.QiankunjieTheme

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/* V1 悬浮胶囊底栏：左右留白、54dp 高、22dp 圆角，FAB 与胶囊并列。 */

data class CompactBottomBarMetrics(
  val actionHeight: Dp,
  val verticalInset: Dp,
  val itemVerticalSpacing: Dp,
  val cornerRadius: Dp,
  val contentVerticalOffset: Dp,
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
  trailing: (@Composable () -> Unit)? = null,
  content: @Composable RowScope.() -> Unit,
) {
  val palette = QiankunjieTheme.palette
  Row(
    modifier = modifier
      .fillMaxWidth()
      .windowInsetsPadding(WindowInsets.navigationBars)
      .padding(start = 10.dp, end = 10.dp, bottom = 14.dp),
    horizontalArrangement = Arrangement.spacedBy(8.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Box(
      modifier = Modifier
        .weight(1f)
        .height(compactBottomBarMetrics.actionHeight)
        .liquidGlass(
          shape = RoundedCornerShape(compactBottomBarMetrics.cornerRadius),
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
    trailing?.invoke()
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
  modifier: Modifier = Modifier,
  onClick: () -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val contentColor = when {
    !enabled -> palette.inkMuted.copy(alpha = 0.38f)
    selected -> palette.accentText
    else -> palette.inkMuted
  }
  val iconScale by animateFloatAsState(
    targetValue = if (selected) 1.08f else 1f,
    animationSpec = spring(dampingRatio = 0.58f, stiffness = 650f),
    label = "bottomNavIconScale",
  )
  val labelAlpha by animateFloatAsState(
    targetValue = if (selected) 1f else 0.9f,
    animationSpec = spring(stiffness = 500f),
    label = "bottomNavLabelAlpha",
  )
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
  Column(
    modifier = modifier
      .height(44.dp)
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
        interactionSource = remember { MutableInteractionSource() },
        indication = null,
        enabled = enabled,
        role = Role.Tab,
        onClick = onClick,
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
          .graphicsLayer(scaleX = iconScale, scaleY = iconScale, rotationZ = refreshRotation),
        tint = contentColor,
      )
      if (badgeCount != null && badgeCount > 0) {
        val pulse = remember { Animatable(1f) }
        LaunchedEffect(badgeCount) {
          pulse.snapTo(1f)
          repeat(2) {
            pulse.animateTo(0.4f, animationSpec = tween(1200))
            pulse.animateTo(1f, animationSpec = tween(1200))
          }
        }
        Surface(
          color = palette.accentGold,
          contentColor = palette.onAccentGold,
          shape = CircleShape,
          modifier = Modifier
            .offset(x = 8.dp, y = (-6).dp)
            .alpha(pulse.value),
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
    Text(
      if (selected && refreshing) "刷新中" else label,
      fontSize = 10.sp,
      fontWeight = if (selected) androidx.compose.ui.text.font.FontWeight.SemiBold else androidx.compose.ui.text.font.FontWeight.Medium,
      color = contentColor,
      modifier = Modifier.alpha(labelAlpha),
      maxLines = 1,
    )
  }
}
