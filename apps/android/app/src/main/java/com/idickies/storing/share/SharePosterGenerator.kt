package com.idickies.storing.share

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.text.LineBreaker
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextUtils
import android.text.TextPaint
import com.idickies.storing.ApiConfiguration
import com.idickies.storing.R
import androidx.core.graphics.withTranslation
import androidx.compose.ui.graphics.toArgb
import com.idickies.storing.library.ArticleDetail
import com.idickies.storing.library.formatChineseArticleDate
import com.idickies.storing.ui.theme.QiankunjiePalette
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import kotlin.math.roundToInt

/**
 * 公开文章海报。正文内容被严格限制在内容安全区，底部扫码区始终独立，
 * 因此长标题或摘要不会再覆盖二维码和扫码提示。
 */
object SharePosterGenerator {

  private const val POSTER_WIDTH_DP = 360
  private const val POSTER_HEIGHT_DP = 520

  internal data class SharePosterLayout(
    val width: Int,
    val height: Int,
    val contentLeft: Int,
    val contentRight: Int,
    val contentTop: Int,
    val contentBottom: Int,
    val coverHeight: Int,
    val qrTop: Int,
    val qrSize: Int,
    val sectionGap: Int,
    val footerHeight: Int,
  )

  internal data class PosterContentSlots(
    val coverHeight: Int,
    val coverBottom: Int,
    val summaryTop: Int,
    val summaryBottom: Int,
  )

  internal fun sharePosterLayout(density: Float): SharePosterLayout {
    fun dp(value: Int) = (value * density).roundToInt()
    val width = dp(POSTER_WIDTH_DP)
    val height = dp(POSTER_HEIGHT_DP)
    val pagePadding = dp(24)
    val qrSize = dp(74)
    val footerHeight = dp(26)
    val sectionGap = dp(20)
    val qrTop = height - pagePadding - footerHeight - qrSize
    return SharePosterLayout(
      width = width,
      height = height,
      contentLeft = pagePadding,
      contentRight = width - pagePadding,
      contentTop = pagePadding + dp(50),
      contentBottom = qrTop - sectionGap,
      coverHeight = dp(118),
      qrTop = qrTop,
      qrSize = qrSize,
      sectionGap = sectionGap,
      footerHeight = footerHeight,
    )
  }

  /** 在内容安全区内先为摘要预留位置，再分配封面高度。 */
  internal fun posterContentSlots(
    availableHeight: Int,
    preferredCoverHeight: Int,
    summaryHeight: Int,
    sectionGap: Int,
    coverBottomGap: Int,
  ): PosterContentSlots {
    val coverHeight = minOf(
      preferredCoverHeight,
      (availableHeight - summaryHeight - sectionGap - coverBottomGap).coerceAtLeast(0),
    )
    val summaryTop = coverHeight + if (summaryHeight > 0) coverBottomGap else 0
    return PosterContentSlots(
      coverHeight = coverHeight,
      coverBottom = coverHeight,
      summaryTop = summaryTop,
      summaryBottom = summaryTop + summaryHeight,
    )
  }

  private val imageClient = OkHttpClient.Builder()
    .followRedirects(true)
    .followSslRedirects(true)
    .build()

  suspend fun generate(
    context: Context,
    article: ArticleDetail,
    publicUrl: String,
    palette: QiankunjiePalette,
  ): Bitmap = withContext(Dispatchers.Default) {
    val density = context.resources.displayMetrics.density
    val layout = sharePosterLayout(density)
    val bitmap = Bitmap.createBitmap(layout.width, layout.height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)

    val bgColor = palette.canvasBackground.toArgb()
    val textPrimary = palette.inkPrimary.toArgb()
    val textSecondary = palette.inkSecondary.toArgb()
    val accentColor = palette.accentText.toArgb()
    val dividerColor = palette.hairlineStrong.toArgb()
    val coverFallback = palette.elevatedSurface.toArgb()

    canvas.drawColor(bgColor)

    val contentLeft = layout.contentLeft.toFloat()
    val contentRight = layout.contentRight.toFloat()
    val contentWidth = layout.contentRight - layout.contentLeft
    var cursorY = layout.contentTop

    drawBrandHeader(context, canvas, layout, density, accentColor, textSecondary, dividerColor)

    val metadata = listOfNotNull(
      article.category?.name,
      formatChineseArticleDate(article.publishTime) ?: formatChineseArticleDate(article.createdAt),
    ).filter { it.isNotBlank() }.joinToString(" · ")
    if (metadata.isNotBlank()) {
      val metadataPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        color = accentColor
        textSize = 10 * density
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
      }
      canvas.drawText(metadata, contentLeft, cursorY + 10 * density, metadataPaint)
      cursorY += (20 * density).roundToInt()
    }

    val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = textPrimary
      textSize = 23 * density
      typeface = Typeface.create("sans-serif", Typeface.BOLD)
    }
    val titleLayout = createStaticLayout(article.displayTitle, titlePaint, contentWidth, maxLines = 2)
    canvas.withTranslation(contentLeft, cursorY.toFloat()) { titleLayout.draw(canvas) }
    cursorY += titleLayout.height + (12 * density).roundToInt()

    val sourceText = buildString {
      append(article.source.orEmpty())
      if (!article.author.isNullOrBlank()) {
        if (isNotEmpty()) append(" · ")
        append(article.author)
      }
    }
    if (sourceText.isNotBlank()) {
      val sourcePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        color = textSecondary
        textSize = 11 * density
      }
      canvas.drawText(sourceText, contentLeft, cursorY + 11 * density, sourcePaint)
      cursorY += (22 * density).roundToInt()
    }

    val summaryPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = textSecondary
      textSize = 12 * density
    }
    val summaryLayout = article.aiSummary?.takeIf { it.isNotBlank() }?.let { summary ->
      createStaticLayout(
        text = summary.take(72) + if (summary.length > 72) "…" else "",
        paint = summaryPaint,
        width = contentWidth - (10 * density).roundToInt(),
        maxLines = 2,
      )
    }
    val contentSlots = posterContentSlots(
      availableHeight = layout.contentBottom - cursorY,
      preferredCoverHeight = layout.coverHeight,
      summaryHeight = summaryLayout?.height ?: 0,
      sectionGap = layout.sectionGap,
      coverBottomGap = (18 * density).roundToInt(),
    )
    if (contentSlots.coverHeight > (56 * density).roundToInt()) {
      val coverRect = RectF(contentLeft, cursorY.toFloat(), contentRight, (cursorY + contentSlots.coverHeight).toFloat())
      canvas.drawRoundRect(coverRect, 8 * density, 8 * density, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = coverFallback })
      val coverBitmap = loadBitmap(resolveCoverUrl(article.coverImage, ApiConfiguration.baseUrl).orEmpty())
      if (coverBitmap != null) {
        val srcRect = calculateCenterCropSrc(coverBitmap.width, coverBitmap.height, coverRect.width(), coverRect.height())
        canvas.save()
        val clipPath = Path().apply {
          addRoundRect(coverRect, 8 * density, 8 * density, Path.Direction.CW)
        }
        canvas.clipPath(clipPath)
        canvas.drawBitmap(coverBitmap, srcRect, coverRect, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        canvas.restore()
      }
      cursorY += contentSlots.coverHeight
    }

    summaryLayout?.let {
      val summaryTop = cursorY + (contentSlots.summaryTop - contentSlots.coverBottom)
      val summaryAccent = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accentColor; strokeWidth = 2 * density }
      canvas.drawLine(contentLeft, summaryTop.toFloat(), contentLeft, (summaryTop + it.height).toFloat(), summaryAccent)
      canvas.withTranslation(contentLeft + 10 * density, summaryTop.toFloat()) { it.draw(canvas) }
    }

    drawQrSection(canvas, layout, density, publicUrl, textPrimary, textSecondary, accentColor, dividerColor)
    drawFooterSignature(context, canvas, layout, density, textSecondary, accentColor)

    bitmap
  }

  private fun drawFooterSignature(
    context: Context,
    canvas: Canvas,
    layout: SharePosterLayout,
    density: Float,
    textSecondary: Int,
    accentColor: Int,
  ) {
    val left = layout.contentLeft.toFloat()
    val baseline = layout.height - 9 * density
    val logoSize = 14 * density
    val logoTop = baseline - logoSize + 2 * density
    val logoBitmap = BitmapFactory.decodeResource(context.resources, R.drawable.brand_logo)
    var textLeft = left
    if (logoBitmap != null) {
      val rect = RectF(left, logoTop, left + logoSize, logoTop + logoSize)
      canvas.drawBitmap(logoBitmap, null, rect, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
      textLeft = left + logoSize + 6 * density
      logoBitmap.recycle()
    }
    val footerPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = textSecondary
      textSize = 9 * density
      typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }
    canvas.drawText("乾坤戒 · 秘境手札", textLeft, baseline, footerPaint)
    val sealPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = accentColor
      textSize = 8 * density
      typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }
    val seal = "藏书印 · 纳须弥于芥子"
    val sealWidth = sealPaint.measureText(seal)
    val sealRight = layout.contentRight.toFloat()
    val sealLeft = sealRight - sealWidth
    val frameTop = baseline - 8 * density
    val frameBottom = baseline + 3 * density
    val framePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
      color = accentColor
      style = Paint.Style.STROKE
      strokeWidth = 0.8f * density
    }
    canvas.drawRect(sealLeft - 4 * density, frameTop, sealRight + 4 * density, frameBottom, framePaint)
    canvas.drawRect(sealLeft - 6 * density, frameTop - 2 * density, sealRight + 6 * density, frameBottom + 2 * density, framePaint)
    canvas.drawText(seal, sealLeft, baseline, sealPaint)
  }

  private fun drawBrandHeader(
    context: Context,
    canvas: Canvas,
    layout: SharePosterLayout,
    density: Float,
    accentColor: Int,
    textSecondary: Int,
    dividerColor: Int,
  ) {
    val left = layout.contentLeft.toFloat()
    val right = layout.contentRight.toFloat()
    val brandY = 26 * density
    // 顶部眉栏只保留徽标点与公开标识；完整品牌落款与印章放到页脚，避免顶底重复。
    val sealPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
      color = accentColor
      style = Paint.Style.STROKE
      strokeWidth = 1.4f * density
    }
    canvas.drawCircle(left + 5 * density, brandY, 4.5f * density, sealPaint)
    val publicPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = textSecondary
      textSize = 11 * density
      typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }
    val publicText = "公开文章"
    canvas.drawText(publicText, right - publicPaint.measureText(publicText), brandY + 5 * density, publicPaint)
    canvas.drawLine(left, 40 * density, right, 40 * density, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dividerColor; strokeWidth = density })
  }

  private fun drawQrSection(
    canvas: Canvas,
    layout: SharePosterLayout,
    density: Float,
    publicUrl: String,
    textPrimary: Int,
    textSecondary: Int,
    accentColor: Int,
    dividerColor: Int,
  ) {
    val qrTop = layout.qrTop
    val qrLeft = layout.contentLeft
    val qrSize = layout.qrSize
    canvas.drawLine(
      layout.contentLeft.toFloat(),
      (qrTop - layout.sectionGap).toFloat(),
      layout.contentRight.toFloat(),
      (qrTop - layout.sectionGap).toFloat(),
      Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dividerColor; strokeWidth = density },
    )
    val qrRect = RectF(qrLeft.toFloat(), qrTop.toFloat(), (qrLeft + qrSize).toFloat(), (qrTop + qrSize).toFloat())
    canvas.drawRoundRect(qrRect, 2 * density, 2 * density, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFFFFFFFF.toInt() })
    canvas.drawBitmap(QRCodeGenerator.generate(publicUrl, qrSize), qrLeft.toFloat(), qrTop.toFloat(), Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))

    val textLeft = qrLeft + qrSize + (16 * density).roundToInt()
    val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
      color = textPrimary
      textSize = 15 * density
      typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }
    canvas.drawText("扫码阅读全文", textLeft.toFloat(), qrTop + 24 * density, titlePaint)
    val hintPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { color = textSecondary; textSize = 10 * density }
    canvas.drawText("在乾坤戒中继续阅读、收藏与整理", textLeft.toFloat(), qrTop + 44 * density, hintPaint)
    val urlPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { color = accentColor; textSize = 9 * density }
    val shortUrl = publicUrl.removePrefix("https://").removePrefix("http://").take(34)
    canvas.drawText(shortUrl, textLeft.toFloat(), qrTop + 61 * density, urlPaint)
  }

  private fun calculateCenterCropSrc(srcWidth: Int, srcHeight: Int, dstWidth: Float, dstHeight: Float): Rect {
    val srcRatio = srcWidth.toFloat() / srcHeight
    val dstRatio = dstWidth / dstHeight
    return if (srcRatio > dstRatio) {
      val newWidth = (srcHeight * dstRatio).toInt()
      val left = (srcWidth - newWidth) / 2
      Rect(left, 0, left + newWidth, srcHeight)
    } else {
      val newHeight = (srcWidth / dstRatio).toInt()
      val top = (srcHeight - newHeight) / 2
      Rect(0, top, srcWidth, top + newHeight)
    }
  }

  internal fun resolveCoverUrl(rawUrl: String?, apiBaseUrl: String): String? {
    val value = rawUrl?.trim()?.takeIf { it.isNotEmpty() } ?: return null
    return runCatching { java.net.URI(apiBaseUrl).resolve(value).toString() }.getOrNull()
  }

  private suspend fun loadBitmap(url: String): Bitmap? = withContext(Dispatchers.IO) {
    if (url.isBlank()) return@withContext null
    try {
      val request = Request.Builder()
        .url(url)
        .header("Accept", "image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8")
        .header("User-Agent", "Qiankunjie-Android/1.0")
        .build()
      imageClient.newCall(request).execute().use { response ->
        if (!response.isSuccessful) return@use null
        if ((response.body?.contentLength() ?: 0L) > MAX_COVER_BYTES) return@use null
        val bytes = response.body?.bytes() ?: return@use null
        if (bytes.size > MAX_COVER_BYTES) return@use null
        decodeSampled(bytes)
      }
    } catch (_: Exception) {
      null
    }
  }

  /** 先读边界算 inSampleSize，把 4K 原图限制到合理像素，避免海报生成阶段 OOM。 */
  private fun decodeSampled(bytes: ByteArray, maxDimension: Int = 2000): Bitmap? {
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
    var sample = 1
    while (bounds.outWidth / (sample * 2) >= maxDimension || bounds.outHeight / (sample * 2) >= maxDimension) {
      sample *= 2
    }
    val options = BitmapFactory.Options().apply { inSampleSize = sample }
    return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
  }

  private const val MAX_COVER_BYTES = 25L * 1024 * 1024

  @Suppress("DEPRECATION")
  private fun createStaticLayout(text: String, paint: TextPaint, width: Int, maxLines: Int): StaticLayout {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
      StaticLayout.Builder.obtain(text, 0, text.length, paint, width)
        .setMaxLines(maxLines)
        .setEllipsize(TextUtils.TruncateAt.END)
        .setAlignment(Layout.Alignment.ALIGN_NORMAL)
        .setLineSpacing(0f, 1.35f)
        .setBreakStrategy(LineBreaker.BREAK_STRATEGY_SIMPLE)
        .build()
    } else {
      StaticLayout(text, paint, width, Layout.Alignment.ALIGN_NORMAL, 1.35f, 0f, true)
    }
  }
}
