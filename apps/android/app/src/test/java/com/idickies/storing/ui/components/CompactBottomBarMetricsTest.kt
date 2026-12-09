package com.idickies.storing.ui.components

import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CompactBottomBarMetricsTest {
  @Test
  fun `compact bottom bar uses the V1 54 dp floating pill geometry`() {
    assertEquals(54.dp, compactBottomBarMetrics.actionHeight)
    assertEquals(0.dp, compactBottomBarMetrics.verticalInset)
    assertEquals(54.dp, compactBottomBarMetrics.totalHeight)
    assertEquals(2.dp, compactBottomBarMetrics.itemVerticalSpacing)
    assertEquals(22.dp, compactBottomBarMetrics.cornerRadius)
    assertEquals(0.dp, compactBottomBarMetrics.contentVerticalOffset)
  }
}

class CompactBottomBarDarkBaselineTest {
  @Test
  fun `dark navigation keeps the shared refined vertical rhythm and shadow`() {
    val metrics = compactBottomBarItemMetrics(isDark = true)

    assertEquals(2.dp, metrics.itemVerticalSpacing)
    assertEquals(0.dp, metrics.contentVerticalOffset)
    assertEquals(14.dp, metrics.shadowElevation)
  }
}

class CompactBottomBarSelectionStyleTest {
  @Test
  fun `两套主题的选中项都使用 accentSoftPill 胶囊容器`() {
    assertEquals(true, compactBottomBarItemMetrics(isDark = false).showsSelectionContainer)
    assertEquals(true, compactBottomBarItemMetrics(isDark = true).showsSelectionContainer)
  }
}

class CompactBottomBarLabelMetricsTest {
  @Test
  fun `标签容器高度不小于显式行高，展开态文字不被裁切`() {
    val label = compactBottomBarLabelMetrics

    assertEquals(10f, label.fontSize.value)
    assertTrue("行高应不小于字号", label.lineHeight.value >= label.fontSize.value)
    assertTrue(
      "容器高度 ${label.containerHeight.value}dp 应不小于行高 ${label.lineHeight.value}sp",
      label.containerHeight.value >= label.lineHeight.value,
    )
    assertEquals(false, label.includeFontPadding)
  }
}

class CompactBottomBarBadgeMetricsTest {
  @Test
  fun `数字气泡使用无字体内边距的固定行高以保持数字垂直居中`() {
    assertEquals(14.dp, compactBottomBarBadgeMetrics.size)
    assertEquals(8.5.sp, compactBottomBarBadgeMetrics.fontSize)
    assertEquals(13.sp, compactBottomBarBadgeMetrics.lineHeight)
    assertEquals(false, compactBottomBarBadgeMetrics.includeFontPadding)
  }
}
