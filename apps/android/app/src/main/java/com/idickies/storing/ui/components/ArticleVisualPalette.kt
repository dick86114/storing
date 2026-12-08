package com.idickies.storing.ui.components

import androidx.compose.ui.graphics.Color

/**
 * 无封面文章的素雅底纹。旧版高饱和四色占位块已移除；
 * 这里保留确定性映射，供少量需要轻微区分的旧调用方使用。
 */
data class ArticleVisualPalette(
  val start: Color,
  val end: Color,
)

object ArticleVisualPalettes {
  private val palettes = listOf(
    ArticleVisualPalette(Color(0xFFEDE7DC), Color(0xFFF6F1E8)),
    ArticleVisualPalette(Color(0xFFE3E9E6), Color(0xFFF0F4F1)),
    ArticleVisualPalette(Color(0xFFE6E5EC), Color(0xFFF2F1F6)),
    ArticleVisualPalette(Color(0xFFEDE8DD), Color(0xFFF5F1E6)),
  )

  fun forArticle(articleId: Int): ArticleVisualPalette = palettes[Math.floorMod(articleId, palettes.size)]
}
