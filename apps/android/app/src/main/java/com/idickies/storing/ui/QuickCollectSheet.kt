package com.idickies.storing.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.ContentPaste
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.idickies.storing.R
import com.idickies.storing.ui.theme.QiankunjieTheme

/**
 * 「收纳入戒 · 快速采集」Sheet 的纯展示内容，供正式底部弹层与 UI Lab 复用。
 * 结构对齐 V1：品牌头 + 剪贴板横幅 + 紧凑输入行 + 渠道徽标/金色主按钮 + 最近任务。
 */
@Composable
internal fun QuickCollectSheetContent(
  url: String,
  onUrlChange: (String) -> Unit,
  clipboardUrl: String,
  submitting: Boolean,
  message: String?,
  submissionAccepted: Boolean,
  onSubmit: () -> Unit,
  onDismiss: () -> Unit,
  onPasteFromClipboard: () -> Unit,
  recentJobTitle: String? = null,
  recentJobStatus: String? = null,
) {
  val palette = QiankunjieTheme.palette
  val messageColor = if (submissionAccepted) palette.accentText else palette.semanticError
  Column(
    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp).padding(bottom = 20.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    Row(
      modifier = Modifier.fillMaxWidth(),
      horizontalArrangement = Arrangement.SpaceBetween,
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
        Image(
          painter = painterResource(R.drawable.brand_logo),
          contentDescription = "乾坤戒产品标志",
          modifier = Modifier.size(20.dp),
        )
        Text(
          "收纳入戒 · 快速采集",
          fontSize = 13.5.sp,
          lineHeight = 18.sp,
          fontWeight = androidx.compose.ui.text.font.FontWeight.Bold,
          color = palette.inkPrimary,
        )
      }
      Box(
        modifier = Modifier
          .size(26.dp)
          .clickable(onClick = onDismiss),
        contentAlignment = Alignment.Center,
      ) {
        Icon(Icons.Outlined.Close, contentDescription = "关闭快速采集", modifier = Modifier.size(14.dp), tint = palette.inkMuted)
      }
    }

    if (clipboardUrl.isNotBlank()) {
      Row(
        modifier = Modifier
          .fillMaxWidth()
          .clip(RoundedCornerShape(9.dp))
          .background(palette.accentSoftPill)
          .border(1.dp, palette.accentBorder, RoundedCornerShape(9.dp))
          .padding(horizontal = 10.dp, vertical = 7.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
      ) {
        Text(
          "剪贴板：${clipboardUrl}",
          fontSize = 11.sp,
          lineHeight = 15.sp,
          color = palette.inkSecondary,
          maxLines = 1,
          overflow = TextOverflow.Ellipsis,
          modifier = Modifier.weight(1f),
        )
        Text(
          "一键填入",
          fontSize = 10.5.sp,
          lineHeight = 14.sp,
          fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
          color = palette.onAccentGold,
          modifier = Modifier
            .clip(RoundedCornerShape(6.dp))
            .background(palette.accentGold)
            .clickable { onUrlChange(clipboardUrl) }
            .padding(horizontal = 8.dp, vertical = 3.dp),
        )
      }
    }

    Row(
      modifier = Modifier
        .fillMaxWidth()
        .clip(RoundedCornerShape(10.dp))
        .background(palette.canvasBackground)
        .border(1.dp, palette.hairlineStrong, RoundedCornerShape(10.dp))
        .padding(horizontal = 10.dp, vertical = 8.dp),
      horizontalArrangement = Arrangement.spacedBy(7.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Icon(Icons.Outlined.Link, contentDescription = null, tint = palette.inkMuted, modifier = Modifier.size(14.dp))
      Box(modifier = Modifier.weight(1f)) {
        if (url.isBlank()) {
          Text("粘贴文章或网页链接…", fontSize = 12.sp, color = palette.inkMuted)
        }
        BasicTextField(
          value = url,
          onValueChange = onUrlChange,
          singleLine = true,
          textStyle = androidx.compose.ui.text.TextStyle(fontSize = 12.sp, color = palette.inkPrimary),
          cursorBrush = SolidColor(palette.accentGold),
          keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
          keyboardActions = KeyboardActions(onDone = { if (url.isNotBlank() && !submitting) onSubmit() }),
          modifier = Modifier.fillMaxWidth(),
        )
      }
      if (clipboardUrl.isBlank()) {
        Box(
          modifier = Modifier.size(24.dp).clickable(onClick = onPasteFromClipboard),
          contentAlignment = Alignment.Center,
        ) {
          Icon(Icons.Outlined.ContentPaste, contentDescription = "从剪贴板粘贴", tint = palette.inkMuted, modifier = Modifier.size(14.dp))
        }
      }
    }

    Row(
      modifier = Modifier.fillMaxWidth(),
      horizontalArrangement = Arrangement.SpaceBetween,
      verticalAlignment = Alignment.CenterVertically,
    ) {
      val wechatChannel = url.contains("mp.weixin.qq.com", ignoreCase = true)
      Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(modifier = Modifier.size(6.dp).background(if (wechatChannel) palette.accentJade else palette.inkMuted, CircleShape))
        Text(
          when {
            url.isBlank() -> "粘贴任意公开网页链接即可收纳入戒"
            wechatChannel -> "微信专用正文通道"
            else -> "SingleFile 完整网页镜像"
          },
          fontSize = 11.sp,
          lineHeight = 15.sp,
          fontWeight = androidx.compose.ui.text.font.FontWeight.Medium,
          color = if (wechatChannel) palette.accentJade else palette.inkMuted,
        )
      }
      Text(
        if (submitting) "正在收纳入戒…" else "收纳入戒",
        fontSize = 12.sp,
        lineHeight = 16.sp,
        fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
        color = palette.onAccentGold,
        modifier = Modifier
          .clip(RoundedCornerShape(9.dp))
          .background(if (url.isNotBlank()) palette.accentGold else palette.accentGold.copy(alpha = 0.5f))
          .clickable(enabled = url.isNotBlank() && !submitting, onClick = onSubmit)
          .padding(horizontal = 14.dp, vertical = 7.dp),
      )
    }

    message?.let { text ->
      Text(text, color = messageColor, fontSize = 11.sp)
    }

    recentJobTitle?.let { title ->
      Row(
        modifier = Modifier
          .fillMaxWidth()
          .clip(RoundedCornerShape(9.dp))
          .background(palette.subtleFill)
          .border(1.dp, palette.hairline, RoundedCornerShape(9.dp))
          .padding(horizontal = 10.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
      ) {
        Row(
          modifier = Modifier.weight(1f),
          horizontalArrangement = Arrangement.spacedBy(2.dp),
          verticalAlignment = Alignment.CenterVertically,
        ) {
          Text("最近任务：", fontSize = 11.sp, lineHeight = 15.sp, color = palette.inkMuted)
          Text(
            title,
            fontSize = 11.sp,
            lineHeight = 15.sp,
            fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
            color = palette.inkPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
          )
        }
        Text(
          recentJobStatus ?: "已入收件箱",
          fontSize = 11.sp,
          fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
          color = palette.accentJade,
          maxLines = 1,
        )
      }
    }
  }
}
