package com.idickies.storing.update

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.security.MessageDigest
import javax.inject.Inject
import javax.inject.Named
import javax.inject.Singleton

@Singleton
class UpdateInstaller @Inject constructor(
  // 外部更新源（GitHub/镜像）专用客户端，绝不携带 Storing Bearer/设备头。
  @Named("external") private val client: OkHttpClient,
  @ApplicationContext private val context: Context,
) {
  suspend fun downloadVerifyAndInstall(
    release: AndroidRelease,
    updateSource: UpdateSource = UpdateSource.Official,
    onProgress: (UpdateStage, Float?) -> Unit = { _, _ -> },
  ) = withContext(Dispatchers.IO) {
    val updateDirectory = File(context.cacheDir, "updates").apply { mkdirs() }
    val output = File(updateDirectory, "qiankunjie-${release.versionCode}.apk")
    val digest = MessageDigest.getInstance("SHA-256")
    val downloadUrl = updateSource.resolve(release.apkUrl)
      ?: throw IllegalStateException("更新源只支持 GitHub Release APK 地址")
    client.newCall(Request.Builder().url(downloadUrl).build()).execute().use { response ->
      if (!response.isSuccessful) throw IllegalStateException("下载更新失败：HTTP ${response.code}")
      val body = response.body ?: throw IllegalStateException("下载更新失败：响应为空")
      val totalBytes = body.contentLength()
      var bytesRead = 0L
      var lastReportedPercent = -1
      var lastEmitAtMs = 0L
      onProgress(UpdateStage.DOWNLOADING, 0f)
      body.byteStream().use { input ->
        output.outputStream().use { destination ->
          val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
          while (true) {
            val count = input.read(buffer)
            if (count < 0) break
            bytesRead += count
            digest.update(buffer, 0, count)
            destination.write(buffer, 0, count)
            // 进度按每 1% 或每 100ms 节流，避免每 8KB 重绘整棵界面。
            val fraction = downloadProgressFraction(bytesRead, totalBytes)
            val percent = fraction?.let { (it * 100).toInt() } ?: -1
            val now = System.currentTimeMillis()
            if (percent != lastReportedPercent || now - lastEmitAtMs >= 100) {
              lastReportedPercent = percent
              lastEmitAtMs = now
              onProgress(UpdateStage.DOWNLOADING, fraction)
            }
          }
        }
      }
    }
    onProgress(UpdateStage.VERIFYING, null)
    if (!digest.digest().joinToString("") { "%02x".format(it) }.equals(release.sha256, ignoreCase = true)) {
      output.delete()
      throw IllegalStateException("下载包校验失败，已拒绝安装")
    }
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", output)
    onProgress(UpdateStage.INSTALLING, null)
    try {
      context.startActivity(
        Intent(Intent.ACTION_VIEW)
          .setDataAndType(uri, "application/vnd.android.package-archive")
          .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
      )
    } catch (e: ActivityNotFoundException) {
      throw IllegalStateException("未找到系统安装器，请检查是否允许安装未知来源应用", e)
    }
  }
}
