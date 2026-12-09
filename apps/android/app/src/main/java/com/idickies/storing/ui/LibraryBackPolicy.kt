package com.idickies.storing.ui

/** 资料库页面按返回键时应执行的最高优先级动作。 */
enum class LibraryBackAction {
  CloseBulkMenu,
  CloseCategoryPicker,
  CloseArchivePicker,
  ExitBatchMode,
  ExitApplication,
}

/**
 * 返回键决策的纯函数：
 *
 * 弹层 / 菜单 → 批量选分类 / 归档面板 → 退出批量态 → 交给外层做「再返回一次退出」。
 * 只要仍处于批量态，绝不直接触发退出确认。
 */
object LibraryBackPolicy {
  fun resolve(
    batchMode: Boolean,
    bulkMenuExpanded: Boolean,
    categoryPickerOpen: Boolean,
    archivePickerOpen: Boolean,
  ): LibraryBackAction = when {
    bulkMenuExpanded -> LibraryBackAction.CloseBulkMenu
    categoryPickerOpen -> LibraryBackAction.CloseCategoryPicker
    archivePickerOpen -> LibraryBackAction.CloseArchivePicker
    batchMode -> LibraryBackAction.ExitBatchMode
    else -> LibraryBackAction.ExitApplication
  }
}
