package com.idickies.storing.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Download
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.idickies.storing.update.AndroidRelease
import com.idickies.storing.update.ReleaseMarkdownBlock
import com.idickies.storing.update.UpdateStage
import com.idickies.storing.update.parseReleaseMarkdown
import com.idickies.storing.update.updateStageLabel
import com.idickies.storing.ui.theme.QiankunjieRadius
import com.idickies.storing.ui.theme.QiankunjieTheme

/** 更新弹窗的纯展示参数，供单元测试锁定「头固定 · 中可滚 · 底常驻」结构。 */
object AppUpdateDialogPresentation {
  const val MAX_HEIGHT_FRACTION = 0.80f

  data class Spec(
    val maxHeightFraction: Float,
    val notesIndependentlyScrollable: Boolean,
    val primaryActionPinned: Boolean,
    val showIgnore: Boolean,
    val showLater: Boolean,
  )

  fun spec(mandatory: Boolean): Spec = Spec(
    maxHeightFraction = MAX_HEIGHT_FRACTION,
    notesIndependentlyScrollable = true,
    primaryActionPinned = true,
    showIgnore = !mandatory,
    showLater = !mandatory,
  )

  fun versionTransition(currentVersionName: String, nextVersionName: String): String =
    "v$currentVersionName → v$nextVersionName"

  fun notesText(releaseNotes: List<String>): String =
    releaseNotes.joinToString("\n").ifBlank { "此版本包含体验改进。" }
}

/**
 * 三段式更新弹窗：顶部信息固定，中部更新日志独立滚动，底部下载 / 忽略操作常驻。
 * 所有色彩与圆角沿用 QiankunjiePalette / QiankunjieRadius。
 */
@Composable
fun AppUpdateDialog(
  release: AndroidRelease,
  currentVersionName: String,
  mandatory: Boolean,
  downloading: Boolean,
  updateStage: UpdateStage?,
  downloadProgress: Float?,
  installationStarted: Boolean,
  error: String?,
  onDismiss: () -> Unit,
  onDownload: () -> Unit,
  onIgnore: () -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val spec = AppUpdateDialogPresentation.spec(mandatory)
  val maxHeight = (LocalConfiguration.current.screenHeightDp.dp * spec.maxHeightFraction)
  val notesScrollState = rememberScrollState()

  Dialog(
    onDismissRequest = { if (!mandatory && !downloading) onDismiss() },
    properties = DialogProperties(
      usePlatformDefaultWidth = false,
      dismissOnBackPress = !mandatory && !downloading,
      dismissOnClickOutside = !mandatory && !downloading,
    ),
  ) {
    Surface(
      color = palette.elevatedSurface,
      contentColor = palette.inkPrimary,
      shape = RoundedCornerShape(18.dp),
      border = BorderStroke(1.dp, palette.hairline),
      modifier = Modifier
        .fillMaxWidth()
        .padding(horizontal = 20.dp)
        .heightIn(max = maxHeight),
    ) {
      Column(modifier = Modifier.padding(18.dp)) {
        Box(
          modifier = Modifier
            .fillMaxWidth()
            .height(1.dp)
            .background(
              Brush.horizontalGradient(
                listOf(Color.Transparent, palette.accentGold, Color.Transparent),
              ),
            ),
        )
        Row(
          modifier = Modifier.fillMaxWidth().padding(top = 14.dp),
          horizontalArrangement = Arrangement.spacedBy(10.dp),
          verticalAlignment = Alignment.CenterVertically,
        ) {
          androidx.compose.foundation.Image(
            painter = androidx.compose.ui.res.painterResource(com.idickies.storing.R.drawable.brand_logo),
            contentDescription = null,
            modifier = Modifier.size(22.dp),
          )
          Text(
            if (mandatory) "需要更新乾坤戒" else "发现新版本",
            fontSize = 17.sp,
            fontWeight = FontWeight.SemiBold,
            color = palette.inkPrimary,
            modifier = Modifier.weight(1f),
          )
          Surface(
            color = palette.accentSoftPill,
            contentColor = palette.accentText,
            shape = RoundedCornerShape(9.dp),
            border = BorderStroke(1.dp, palette.accentBorder),
          ) {
            Text(
              AppUpdateDialogPresentation.versionTransition(currentVersionName, release.versionName),
              fontSize = 11.sp,
              fontWeight = FontWeight.SemiBold,
              modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
            )
          }
        }
        Text(
          if (mandatory) "此版本需要安装后才能继续使用。" else "新版本已经准备好，可随时下载并安装。",
          fontSize = 12.sp,
          color = palette.inkMuted,
          modifier = Modifier.padding(top = 4.dp),
        )

        Spacer(Modifier.height(12.dp))
        Surface(
          color = palette.listBackground,
          shape = RoundedCornerShape(QiankunjieRadius.Card),
          border = BorderStroke(1.dp, palette.hairline),
          modifier = Modifier.weight(1f, fill = false).fillMaxWidth(),
        ) {
          Box {
            Column(
              modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(notesScrollState)
                .padding(14.dp),
              verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
              Text(
                "更新日志",
                fontSize = 12.5.sp,
                fontWeight = FontWeight.SemiBold,
                color = palette.inkSecondary,
              )
              parseReleaseMarkdown(AppUpdateDialogPresentation.notesText(release.releaseNotes)).forEach { block ->
                when (block) {
                  is ReleaseMarkdownBlock.Heading -> Text(
                    block.text,
                    fontSize = 13.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = palette.inkPrimary,
                    modifier = Modifier.padding(top = 4.dp),
                  )
                  is ReleaseMarkdownBlock.Bullet -> Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    Text("•", color = palette.accentText, fontSize = 13.sp, lineHeight = 20.sp)
                    Text(block.text, color = palette.inkSecondary, fontSize = 13.sp, lineHeight = 20.sp)
                  }
                  is ReleaseMarkdownBlock.Paragraph -> Text(
                    block.text,
                    color = palette.inkSecondary,
                    fontSize = 13.sp,
                    lineHeight = 20.sp,
                  )
                }
              }
            }
            // 滚动暗示：下方仍有日志时叠加柔和渐隐蒙层。
            if (notesScrollState.canScrollForward) {
              Box(
                modifier = Modifier
                  .align(Alignment.BottomCenter)
                  .fillMaxWidth()
                  .height(18.dp)
                  .background(
                    Brush.verticalGradient(
                      listOf(Color.Transparent, palette.listBackground),
                    ),
                  ),
              )
            }
          }
        }

        updateStage?.let { stage ->
          val (_, label) = updateStageLabel(stage, downloadProgress ?: 0f)
          Column(modifier = Modifier.fillMaxWidth().padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
            Text(label, color = palette.accentText, fontSize = 12.sp, fontWeight = FontWeight.Medium)
            if (stage == UpdateStage.DOWNLOADING) {
              LinearProgressIndicator(
                progress = { downloadProgress ?: 0f },
                modifier = Modifier.fillMaxWidth(),
              )
            } else {
              CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
            }
          }
        }
        if (installationStarted) {
          Surface(
            color = palette.subtleFill,
            shape = RoundedCornerShape(12.dp),
            modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
          ) {
            Text(
              "已打开系统安装器，请在系统页面完成安装。",
              color = palette.inkSecondary,
              fontSize = 12.sp,
              modifier = Modifier.padding(11.dp),
            )
          }
        }
        error?.let {
          Text(it, color = androidx.compose.material3.MaterialTheme.colorScheme.error, fontSize = 12.sp, modifier = Modifier.padding(top = 10.dp))
        }

        Button(
          onClick = onDownload,
          enabled = !downloading && !installationStarted,
          shape = RoundedCornerShape(12.dp),
          colors = ButtonDefaults.buttonColors(
            containerColor = palette.accentGold,
            contentColor = palette.onAccentGold,
          ),
          modifier = Modifier
            .fillMaxWidth()
            .padding(top = 14.dp)
            .height(44.dp),
        ) {
          Icon(Icons.Outlined.Download, contentDescription = null, modifier = Modifier.size(18.dp))
          Spacer(Modifier.size(7.dp))
          Text(
            if (downloading) "下载并校验中…" else if (installationStarted) "已打开安装器" else "下载更新",
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
          )
        }
        if (spec.showIgnore || spec.showLater) {
          Row(
            modifier = Modifier.fillMaxWidth().padding(top = 2.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
          ) {
            if (spec.showIgnore) {
              TextButton(onClick = onIgnore, enabled = !downloading) {
                Text("忽略此版本", color = palette.inkMuted, fontSize = 12.sp)
              }
            }
            if (spec.showLater) {
              TextButton(onClick = onDismiss, enabled = !downloading) {
                Text("暂不更新", color = palette.inkSecondary, fontSize = 12.sp)
              }
            }
          }
        }
      }
    }
  }
}
