package com.idickies.storing.ui.theme

import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.StateFlow
import javax.inject.Inject

@HiltViewModel
class AppearanceViewModel @Inject constructor(
  private val preferences: AppearancePreferences,
) : ViewModel() {
  val themeMode: StateFlow<ThemeMode> = preferences.themeMode
  val themeStyle: StateFlow<AppThemeStyle> = preferences.themeStyle
  val uiScale: StateFlow<UiScalePreset> = preferences.uiScale
  val showReaderProgress: StateFlow<Boolean> = preferences.showReaderProgress

  fun selectThemeMode(mode: ThemeMode) = preferences.setThemeMode(mode)
  fun selectThemeStyle(style: AppThemeStyle) = preferences.setThemeStyle(style)
  fun selectUiScale(scale: UiScalePreset) = preferences.setUiScale(scale)
  fun setShowReaderProgress(show: Boolean) = preferences.setShowReaderProgress(show)
}
