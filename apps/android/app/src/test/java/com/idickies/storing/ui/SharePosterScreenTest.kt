package com.idickies.storing.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SharePosterScreenTest {
  @Test
  fun `预览框尺寸严格等比缩放不产生信箱留白`() {
    // 海报 360x520，容器 400x900：受宽度约束，结果应为 400 x (520/360*400)。
    val (width, height) = posterPreviewSize(
      containerWidth = 400f,
      containerHeight = 900f,
      bitmapWidth = 360,
      bitmapHeight = 520,
    )

    assertEquals(400f, width, 0.01f)
    assertEquals(520f / 360f * 400f, height, 0.01f)
    assertEquals(360f / 520f, width / height, 0.0001f)
  }

  @Test
  fun `容器更矮时受高度约束且不超出可用区域`() {
    val (width, height) = posterPreviewSize(
      containerWidth = 400f,
      containerHeight = 300f,
      bitmapWidth = 360,
      bitmapHeight = 520,
    )

    assertTrue(height <= 300f + 0.01f)
    assertTrue(width <= 400f + 0.01f)
    assertEquals(360f / 520f, width / height, 0.0001f)
  }

  @Test
  fun `无效尺寸返回 0 而不是 NaN`() {
    assertEquals(0f to 0f, posterPreviewSize(0f, 100f, 360, 520))
    assertEquals(0f to 0f, posterPreviewSize(100f, 100f, 0, 520))
  }
}
