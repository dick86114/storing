package com.idickies.storing.ui.components

/**
 * 底栏随滚动收小的防抖迟滞状态机。
 *
 * 约定：[onScroll] 的 `deltaDownPx` 为正表示用户正向浏览更多内容（手指上滑、
 * 列表/正文朝文末滚动）。NestedScrollConnection 中 `consumed.y < 0` 时取反即可。
 *
 * - 向下累计超过 24dp → 收小；
 * - 向上累计超过 18dp → 立即展开；
 * - 回顶、文末（>= 0.98）→ 强制展开；
 * - 恢复阅读位置期间 [lock] 锁定展开态；
 * - 方向一变就清零另一方向累计量，10dp 级别的微抖不会触发。
 */
class BottomBarScrollCollapseController(
  private val density: Float = 1f,
  val collapseThresholdDp: Float = 24f,
  val expandThresholdDp: Float = 18f,
  val endProgressThreshold: Float = 0.98f,
  private val topOffsetPx: Int = 40,
) {
  var collapsed: Boolean = false
    private set

  private var locked = false
  private var downAccumulated = 0f
  private var upAccumulated = 0f

  fun lock() {
    locked = true
    reset()
  }

  fun unlock() {
    locked = false
  }

  fun reset() {
    collapsed = false
    downAccumulated = 0f
    upAccumulated = 0f
  }

  /** 返回最新 collapsed 状态，供调用方驱动动画。 */
  fun onScroll(deltaDownPx: Float, scrollY: Int, scrollPercentage: Float): Boolean {
    if (locked) {
      reset()
      return false
    }
    if (scrollY <= topOffsetPx || scrollPercentage >= endProgressThreshold) {
      reset()
      return false
    }
    when {
      deltaDownPx > 0f -> {
        downAccumulated += deltaDownPx
        upAccumulated = 0f
        if (!collapsed && downAccumulated >= collapseThresholdDp * density) {
          collapsed = true
          downAccumulated = 0f
        }
      }
      deltaDownPx < 0f -> {
        upAccumulated += -deltaDownPx
        downAccumulated = 0f
        if (collapsed && upAccumulated >= expandThresholdDp * density) {
          collapsed = false
          upAccumulated = 0f
        }
      }
    }
    return collapsed
  }

  /** 列表已回到顶部时强制展开（滚动回调可能不再触发）。 */
  fun syncAtTop(isAtTop: Boolean): Boolean {
    if (locked) {
      reset()
      return false
    }
    if (isAtTop) reset()
    return collapsed
  }
}
