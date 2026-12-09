package com.idickies.storing.auth

import android.content.Context
import android.os.Build
import com.idickies.storing.BuildConfig
import java.util.UUID

private const val DEVICE_PREFS = "qiankunjie_device"
private const val DEVICE_ID_KEY = "installation_id"

data class DeviceIdentity(
  val deviceId: String,
  val deviceName: String,
  val appVersion: String,
)

fun interface DeviceIdentitySource {
  fun current(): DeviceIdentity
}

class DeviceIdentityProvider(context: Context) : DeviceIdentitySource {
  private val prefs = context.getSharedPreferences(DEVICE_PREFS, Context.MODE_PRIVATE)

  // 设备标识与名称在进程内恒定，缓存后避免每次请求都读取 SharedPreferences。
  @Volatile private var cached: DeviceIdentity? = null

  override fun current(): DeviceIdentity {
    cached?.let { return it }
    return synchronized(this) {
      cached?.let { return it }
      val deviceId = prefs.getString(DEVICE_ID_KEY, null)
        ?: UUID.randomUUID().toString().also { prefs.edit().putString(DEVICE_ID_KEY, it).apply() }
      val deviceName = listOfNotNull(Build.MANUFACTURER, Build.MODEL)
        .joinToString(" ")
        .trim()
        .take(128)
        .ifBlank { "Android device" }
      DeviceIdentity(deviceId, deviceName, BuildConfig.VERSION_NAME).also { cached = it }
    }
  }
}
