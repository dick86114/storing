package com.idickies.storing.update

import android.content.Context
import com.idickies.storing.BuildConfig
import com.idickies.storing.network.MobileReleaseApi
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class UpdateRepository @Inject constructor(
  private val api: MobileReleaseApi,
  private val gitHubTokenStore: GitHubTokenStore,
  @ApplicationContext context: Context,
) {
  private val preferences = context.getSharedPreferences("qiankunjie_update_check", Context.MODE_PRIVATE)

  fun updateSource(): UpdateSource {
    val saved = preferences.getString(KEY_UPDATE_SOURCE, SOURCE_OFFICIAL) ?: SOURCE_OFFICIAL
    return when {
      saved == SOURCE_GH_PROXY -> UpdateSource.GhProxy
      saved.startsWith("custom:") -> UpdateSource.Custom(saved.removePrefix("custom:"))
      else -> UpdateSource.Official
    }
  }

  fun setUpdateSource(source: UpdateSource) {
    val value = when (source) {
      UpdateSource.Official -> SOURCE_OFFICIAL
      UpdateSource.GhProxy -> SOURCE_GH_PROXY
      is UpdateSource.Custom -> if (source.isInvalid) return else "custom:${source.prefixForStorage()}"
    }
    preferences.edit().putString(KEY_UPDATE_SOURCE, value).apply()
  }

  fun gitHubTokenMasked(): String? = gitHubTokenStore.read()?.let(GitHubTokenRules::masked)

  fun saveGitHubToken(value: String) {
    val normalized = requireNotNull(GitHubTokenRules.normalize(value)) { "请输入有效的 GitHub 令牌，且令牌中不能包含空格" }
    gitHubTokenStore.save(normalized)
  }

  fun removeGitHubToken() {
    gitHubTokenStore.clear()
  }

  suspend fun checkOnLaunch(): AndroidRelease? = check(force = false)

  suspend fun checkNow(): AndroidRelease? = check(force = true)

  private suspend fun check(force: Boolean): AndroidRelease? {
    // Debug 包默认不访问发布源；仅 UI Lab / 本地验证可通过 Debug 门禁打开。
    if (BuildConfig.DEBUG && !UpdateDebugCheckGate.enabled) return null
    val previousLastCheck = preferences.getLong(KEY_LAST_CHECK, 0L)
    val now = System.currentTimeMillis()
    val response = api.latest(BuildConfig.VERSION_CODE, gitHubTokenStore.read())
    // 失败不写入时间戳，避免一次弱网就阻塞下一次冷启动检测。
    preferences.edit()
      .putLong(KEY_LAST_CHECK, UpdateCheckPolicy.nextLastCheck(previousLastCheck, response.isSuccessful, now))
      .apply()
    if (!response.isSuccessful) {
      val statusCode = response.code()
      val kind = when (statusCode) {
        424 -> UpdateFailureKind.Token
        408, 429 -> UpdateFailureKind.Server
        in 500..599 -> UpdateFailureKind.Server
        else -> UpdateFailureKind.Other
      }
      val message = if (kind == UpdateFailureKind.Token) {
        "GitHub 令牌无效、已过期或访问额度已用尽"
      } else {
        "更新源返回 HTTP $statusCode"
      }
      throw UpdateCheckException(statusCode, message, kind)
    }
    val release = response.body()
    if (release != null && UpdateCheckPolicy.isIgnoredRelease(
        ignoredVersionCode = preferences.getInt(KEY_IGNORED_VERSION_CODE, 0),
        releaseVersionCode = release.versionCode,
        canIgnore = AndroidReleaseUpdatePolicy.canIgnore(BuildConfig.VERSION_CODE, release),
      )
    ) return null
    return release
  }

  fun ignore(release: AndroidRelease) {
    if (AndroidReleaseUpdatePolicy.canIgnore(BuildConfig.VERSION_CODE, release)) {
      preferences.edit().putInt(KEY_IGNORED_VERSION_CODE, release.versionCode).apply()
    }
  }

  private companion object {
    const val KEY_LAST_CHECK = "last_check"
    const val KEY_IGNORED_VERSION_CODE = "ignored_version_code"
    const val KEY_UPDATE_SOURCE = "update_source"
    const val SOURCE_OFFICIAL = "official"
    const val SOURCE_GH_PROXY = "gh_proxy"
  }
}
