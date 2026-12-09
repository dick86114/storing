package com.idickies.storing.ui.components

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BottomBarScrollCollapseControllerTest {
  @Test
  fun `collapse after scrolling down more than 24dp and expand after 18dp up`() {
    val controller = BottomBarScrollCollapseController(density = 1f)

    assertFalse(controller.onScroll(deltaDownPx = 10f, scrollY = 500, scrollPercentage = 0.3f))
    assertTrue(controller.onScroll(deltaDownPx = 14f, scrollY = 520, scrollPercentage = 0.32f))

    assertTrue(controller.onScroll(deltaDownPx = -10f, scrollY = 510, scrollPercentage = 0.31f))
    assertFalse(controller.onScroll(deltaDownPx = -8f, scrollY = 500, scrollPercentage = 0.3f))
  }

  @Test
  fun `short jitter does not flip the bar`() {
    val controller = BottomBarScrollCollapseController(density = 1f)

    repeat(5) {
      assertFalse(controller.onScroll(10f, scrollY = 400, scrollPercentage = 0.4f))
      assertFalse(controller.onScroll(-10f, scrollY = 390, scrollPercentage = 0.39f))
    }
  }

  @Test
  fun `top and article end force the expanded state`() {
    val controller = BottomBarScrollCollapseController(density = 1f)
    controller.onScroll(40f, scrollY = 500, scrollPercentage = 0.5f)
    assertTrue(controller.collapsed)

    assertFalse(controller.onScroll(0f, scrollY = 0, scrollPercentage = 0f))
    assertFalse(controller.collapsed)

    controller.onScroll(40f, scrollY = 500, scrollPercentage = 0.5f)
    assertTrue(controller.collapsed)
    assertFalse(controller.onScroll(10f, scrollY = 5000, scrollPercentage = 0.99f))
  }

  @Test
  fun `restoring the reading position locks the expanded state`() {
    val controller = BottomBarScrollCollapseController(density = 1f)
    controller.lock()

    assertFalse(controller.onScroll(100f, scrollY = 800, scrollPercentage = 0.6f))
    assertFalse(controller.collapsed)

    controller.unlock()
    assertTrue(controller.onScroll(24f, scrollY = 800, scrollPercentage = 0.6f))
  }
}
