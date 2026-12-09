package com.idickies.storing.ui.components

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Test

class QiankunjieSwitchMetricsTest {
  @Test
  fun `switch uses the v1 exact 38 by 22 track and 16 white thumb`() {
    assertEquals(38.dp, qiankunjieSwitchMetrics.width)
    assertEquals(22.dp, qiankunjieSwitchMetrics.height)
    assertEquals(16.dp, qiankunjieSwitchMetrics.thumbSize)
    assertEquals(3.dp, qiankunjieSwitchMetrics.inset)
  }
}
