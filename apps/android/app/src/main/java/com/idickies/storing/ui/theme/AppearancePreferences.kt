package com.idickies.storing.ui.theme

import android.content.Context
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import javax.inject.Inject
import javax.inject.Singleton

/** 极小的键值存储抽象，让外观偏好在 JVM 单元测试里也能做持久化往返。 */
internal interface AppearanceStorage {
  fun getString(key: String, fallback: String?): String?
  fun getBoolean(key: String, fallback: Boolean): Boolean
  fun putString(key: String, value: String)
  fun putBoolean(key: String, value: Boolean)
}

private class SharedPreferencesAppearanceStorage(
  private val preferences: android.content.SharedPreferences,
) : AppearanceStorage {
  override fun getString(key: String, fallback: String?): String? = preferences.getString(key, fallback)
  override fun getBoolean(key: String, fallback: Boolean): Boolean = preferences.getBoolean(key, fallback)
  override fun putString(key: String, value: String) = preferences.edit().putString(key, value).apply()
  override fun putBoolean(key: String, value: Boolean) = preferences.edit().putBoolean(key, value).apply()
}

internal class InMemoryAppearanceStorage(
  initial: Map<String, String> = emptyMap(),
  initialBooleans: Map<String, Boolean> = emptyMap(),
) : AppearanceStorage {
  private val strings = initial.toMutableMap()
  private val booleans = initialBooleans.toMutableMap()
  override fun getString(key: String, fallback: String?): String? = strings[key] ?: fallback
  override fun getBoolean(key: String, fallback: Boolean): Boolean = booleans[key] ?: fallback
  override fun putString(key: String, value: String) { strings[key] = value }
  override fun putBoolean(key: String, value: Boolean) { booleans[key] = value }
}

@Singleton
class AppearancePreferences internal constructor(
  private val storage: AppearanceStorage,
) {
  @Inject
  constructor(@ApplicationContext context: Context) : this(
    SharedPreferencesAppearanceStorage(context.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)),
  )

  private val mutableThemeMode = MutableStateFlow(parseThemeMode(storage.getString(THEME_MODE_KEY, null)))
  val themeMode = mutableThemeMode.asStateFlow()

  private val mutableThemeStyle = MutableStateFlow(AppThemeStyle.fromName(storage.getString(THEME_STYLE_KEY, null)))
  val themeStyle = mutableThemeStyle.asStateFlow()

  private val mutableUiScale = MutableStateFlow(UiScalePreset.fromName(storage.getString(UI_SCALE_KEY, null)))
  val uiScale = mutableUiScale.asStateFlow()

  private val mutableShowReaderProgress = MutableStateFlow(storage.getBoolean(SHOW_READER_PROGRESS_KEY, true))
  val showReaderProgress = mutableShowReaderProgress.asStateFlow()

  fun setThemeMode(mode: ThemeMode) {
    storage.putString(THEME_MODE_KEY, mode.name)
    mutableThemeMode.value = mode
  }

  fun setThemeStyle(style: AppThemeStyle) {
    if (mutableThemeStyle.value == style) return
    storage.putString(THEME_STYLE_KEY, style.name)
    mutableThemeStyle.value = style
  }

  fun setUiScale(scale: UiScalePreset) {
    if (mutableUiScale.value == scale) return
    storage.putString(UI_SCALE_KEY, scale.name)
    mutableUiScale.value = scale
  }

  fun setShowReaderProgress(show: Boolean) {
    if (mutableShowReaderProgress.value == show) return
    storage.putBoolean(SHOW_READER_PROGRESS_KEY, show)
    mutableShowReaderProgress.value = show
  }

  internal companion object {
    const val PREFERENCES_NAME = "qiankunjie_appearance"
    const val THEME_MODE_KEY = "theme_mode"
    const val THEME_STYLE_KEY = "theme_style"
    const val UI_SCALE_KEY = "ui_scale"
    const val SHOW_READER_PROGRESS_KEY = "show_reader_progress"

    fun parseThemeMode(raw: String?): ThemeMode =
      ThemeMode.entries.firstOrNull { it.name == raw } ?: ThemeMode.System
  }
}
