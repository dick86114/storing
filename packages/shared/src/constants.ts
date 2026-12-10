/**
 * 全站统一分页大小。
 *
 * 历史上这里导出过 `PER_PAGE = 8`，与实际列表（18）不一致且无人引用。
 * 为保持向后兼容仍保留 PER_PAGE 别名，但新代码请使用 DEFAULT_PAGE_SIZE。
 */
export const DEFAULT_PAGE_SIZE = 18;

/** @deprecated 请改用 DEFAULT_PAGE_SIZE */
export const PER_PAGE = DEFAULT_PAGE_SIZE;
