package com.idickies.storing.uilab

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.SideEffect
import androidx.core.view.WindowCompat
import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.QiankunjieTheme
import dagger.hilt.android.AndroidEntryPoint

@AndroidEntryPoint
class UiLabActivity : ComponentActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    enableEdgeToEdge()
    setContent {
      val forcedDarkTheme = intent?.takeIf { it.hasExtra(EXTRA_FORCE_DARK_THEME) }
        ?.getBooleanExtra(EXTRA_FORCE_DARK_THEME, false)
      val themeStyle = AppThemeStyle.fromName(intent?.getStringExtra(EXTRA_THEME_STYLE))
      val dark = forcedDarkTheme ?: androidx.compose.foundation.isSystemInDarkTheme()
      SideEffect {
        WindowCompat.getInsetsController(window, window.decorView).apply {
          isAppearanceLightStatusBars = !dark
          isAppearanceLightNavigationBars = !dark
        }
      }
      QiankunjieTheme(
        themeStyle = themeStyle,
        darkTheme = forcedDarkTheme ?: androidx.compose.foundation.isSystemInDarkTheme(),
      ) {
        UiLabScreen(
          initialScenario = UiLabScenario.fromRoute(intent?.getStringExtra(EXTRA_SCENARIO)),
          onClose = ::finish,
          captureMode = intent?.getBooleanExtra(EXTRA_CAPTURE_MODE, false) == true,
          initialMenuExpanded = intent?.getBooleanExtra(EXTRA_EXPAND_MENU, false) == true,
        )
      }
    }
  }

  companion object {
    const val EXTRA_SCENARIO = "com.idickies.storing.uilab.SCENARIO"
    const val EXTRA_FORCE_DARK_THEME = "com.idickies.storing.uilab.FORCE_DARK_THEME"
    const val EXTRA_THEME_STYLE = "com.idickies.storing.uilab.THEME_STYLE"
    const val EXTRA_CAPTURE_MODE = "com.idickies.storing.uilab.CAPTURE_MODE"
    const val EXTRA_EXPAND_MENU = "com.idickies.storing.uilab.EXPAND_MENU"
  }
}
