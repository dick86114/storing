package com.idickies.storing.library

/** 删除 / 批量删除的异步进度快照，供列表顶部浮条与详情页反馈共享。 */
data class DeleteProgressState(
  val targetIds: Set<Int>,
  val totalCount: Int,
  val completedCount: Int,
  val progress: Float,
  val isPermanent: Boolean,
  val finished: Boolean = false,
  val message: String,
)

/**
 * 删除进度的纯函数策略：
 * 0f → 请求进行中的 intermediate → 接口完成后 1.0f，失败则整体回滚（UI 直接置空）。
 */
object DeleteProgressPolicy {
  fun start(targetIds: Set<Int>, isPermanent: Boolean): DeleteProgressState {
    val total = targetIds.size
    return DeleteProgressState(
      targetIds = targetIds,
      totalCount = total,
      completedCount = 0,
      progress = 0f,
      isPermanent = isPermanent,
      finished = false,
      message = pendingMessage(0, total, isPermanent),
    )
  }

  fun advance(state: DeleteProgressState, completedCount: Int): DeleteProgressState {
    val completed = completedCount.coerceIn(0, state.totalCount)
    return state.copy(
      completedCount = completed,
      progress = progressFor(completed, state.totalCount),
      message = pendingMessage(completed, state.totalCount, state.isPermanent),
    )
  }

  /** 请求返回后立刻推进到 1.0f，并展示「已删除 N 篇」的成功态。 */
  fun finish(state: DeleteProgressState, deletedCount: Int = state.totalCount): DeleteProgressState {
    val deleted = deletedCount.coerceIn(0, state.totalCount)
    return state.copy(
      completedCount = deleted,
      progress = 1f,
      finished = true,
      message = if (deleted > 0) "已删除 $deleted 篇" else "没有可删除的文章",
    )
  }

  fun progressFor(completedCount: Int, totalCount: Int): Float =
    if (totalCount <= 0) 0f else (completedCount.toFloat() / totalCount).coerceIn(0f, 1f)

  fun pendingMessage(completedCount: Int, totalCount: Int, isPermanent: Boolean): String {
    val verb = if (isPermanent) "正在永久删除" else "正在清理"
    return "$verb $completedCount / $totalCount 篇…"
  }

  /** 失败时回滚未成功的目标，恢复列表显示。 */
  fun rollbackTargets(state: DeleteProgressState, succeeded: Collection<Int>): Set<Int> =
    state.targetIds - succeeded.toSet()
}
