package com.idickies.storing.notification

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.idickies.storing.MainActivity
import com.idickies.storing.R

object DeepAnalysisNotificationHelper {
  const val channelId = "deep_analysis"
  private const val channelName = "深度报告"

  fun ensureChannel(context: Context) {
    val manager = context.getSystemService(NotificationManager::class.java)
    manager.createNotificationChannel(
      NotificationChannel(channelId, channelName, NotificationManager.IMPORTANCE_DEFAULT),
    )
  }

  fun notify(context: Context, notificationId: Int, articleId: Int, userId: Int, body: String) {
    // 与采集通知对齐：Android 13+ 未授予通知权限时直接跳过，避免静默失败/异常。
    if (android.os.Build.VERSION.SDK_INT >= 33 &&
      ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
    ) return
    val intent = Intent(context, MainActivity::class.java)
      .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
      .putExtra(MainActivity.EXTRA_ARTICLE_ID, articleId)
      .putExtra(MainActivity.EXTRA_DEEP_ANALYSIS_ID, notificationId)
      .putExtra(MainActivity.EXTRA_DEEP_ANALYSIS_USER_ID, userId)
    val pendingIntent = PendingIntent.getActivity(
      context,
      notificationId,
      intent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    val notification = NotificationCompat.Builder(context, channelId)
      .setSmallIcon(R.drawable.ic_qiankunjie_mark)
      .setContentTitle("深度报告已生成")
      .setContentText(body)
      .setAutoCancel(true)
      .setContentIntent(pendingIntent)
      .build()
    context.getSystemService(NotificationManager::class.java).notify(notificationId, notification)
  }
}
