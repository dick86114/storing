package com.idickies.storing.uilab

enum class UiLabScenario(
  val route: String,
  val title: String,
) {
  Login("login", "登录"),
  Library("library", "资料库"),
  LibraryCard("library-card", "卡片列表"),
  Archive("archive", "归档"),
  Search("search", "搜索"),
  Empty("empty", "空状态"),
  Reader("reader", "阅读器"),
  DeepAnalysis("deep-analysis", "深度解析"),
  Collect("collect", "快速采集"),
  Poster("poster", "分享海报"),
  Share("share", "分享采集"),
  Tasks("tasks", "采集任务"),
  States("states", "状态反馈"),
  Settings("settings", "设置"),
  Categories("categories", "分类管理"),
  CategoryPicker("category-picker", "分类选择器"),
  CategoryManagementError("category-management-error", "分类错误态");

  companion object {
    fun fromRoute(route: String?): UiLabScenario = entries.firstOrNull { it.route == route } ?: Library
  }
}
