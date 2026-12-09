package com.idickies.storing.ui.components

import androidx.compose.ui.graphics.Color

/**
 * 无封面文章的确定性底纹。旧版高饱和四色已移除；
 * 深浅色各自提供低对比纸/墨底，避免浅色硬编码在深色主题里发白。
 */
data class ArticleVisualPalette(
  val start: Color,
  val end: Color,
)

object ArticleVisualPalettes {
  private val lightPalettes = listOf(
    ArticleVisualPalette(Color(0xFFEDE7DC), Color(0xFFF6F1E8)),
    ArticleVisualPalette(Color(0xFFE3E9E6), Color(0xFFF0F4F1)),
    ArticleVisualPalette(Color(0xFFE6E5EC), Color(0xFFF2F1F6)),
    ArticleVisualPalette(Color(0xFFEDE8DD), Color(0xFFF5F1E6)),
  )
  private val darkPalettes = listOf(
    ArticleVisualPalette(Color(0xFF172320), Color(0xFF101817)),
    ArticleVisualPalette(Color(0xFF16211F), Color(0xFF0E1716)),
    ArticleVisualPalette(Color(0xFF1A1F2A), Color(0xFF11141C)),
    ArticleVisualPalette(Color(0xFF1D2018), Color(0xFF12150F)),
  )

  fun forArticle(articleId: Int, isDark: Boolean = false): ArticleVisualPalette {
    val palettes = if (isDark) darkPalettes else lightPalettes
    return palettes[Math.floorMod(articleId, palettes.size)]
  }
}
