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
  CategoryManagementError("category-management-error", "分类错误态"),
  R5Update("r5-update", "v3.6.2 更新弹窗"),
  R5BulkTop("r5-bulk-top", "v3.6.2 吸顶批量栏"),
  R5BulkScrolled("r5-bulk-scrolled", "v3.6.2 吸顶批量栏 · 下滑后"),
  R5Favorite("r5-favorite", "v3.6.2 收藏反馈"),
  R5DeleteProgress("r5-delete-progress", "v3.6.2 删除进度"),
  R5BottomBar("r5-bottom-bar", "v3.6.2 底栏收放"),
  R5ExternalJump("r5-external-jump", "v3.6.2 外链确认");

  companion object {
    fun fromRoute(route: String?): UiLabScenario = entries.firstOrNull { it.route == route } ?: Library
  }
}
