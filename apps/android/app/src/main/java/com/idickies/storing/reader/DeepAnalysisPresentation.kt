package com.idickies.storing.reader

import com.idickies.storing.library.DeepAnalysisReport

object DeepAnalysisPresentation {
  val RUNNING = "running"
  val DONE = "done"
  val FAILED = "failed"
  const val offlineSubmitAllowed = false

  fun of(status: String?): String = when (status) {
    "queued", "running" -> RUNNING
    "succeeded" -> DONE
    "failed" -> FAILED
    else -> "idle"
  }

  /**
   * 只有确实存在可删除的报告时才显示「删除报告」：
   * 未生成 / 排队中 / 生成中 / 失败且无旧报告 / 离线只读 一律不可删除。
   */
  fun hasDeletableDeepAnalysis(hasReport: Boolean, status: String?, offline: Boolean): Boolean =
    !offline && (hasReport || status == "succeeded")

  fun hasDeletableDeepAnalysis(report: DeepAnalysisReport?, status: String?, offline: Boolean): Boolean =
    hasDeletableDeepAnalysis(report != null, status, offline)
}

object DeepAnalysisSheetSections {
  val all = listOf(
    "一段看懂",
    "核心论点",
    "论证链路",
    "关键信息与数据",
    "不同观点",
    "风险与局限",
    "行动指引",
    "延伸问题",
    "阅读路径",
  )
}
