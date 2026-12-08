package com.idickies.storing.ui

import android.content.Context
import androidx.lifecycle.ViewModel
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import javax.inject.Inject
import javax.inject.Singleton

data class ReadingJournalSnapshot(
  val todayCount: Int = 0,
  val streakDays: Int = 0,
)

/**
 * 「纳须弥 · 今日阅历」本地小统计：只记录本机当天打开过的文章 id，
 * 不改变服务端业务，也不上传任何阅读行为。
 */
@Singleton
class ReadingJournalStore @Inject constructor(
  @ApplicationContext context: Context,
) {
  private val preferences = context.getSharedPreferences("qiankunjie_reading_journal", Context.MODE_PRIVATE)
  private val mutableSnapshot = MutableStateFlow(computeSnapshot())
  val snapshot = mutableSnapshot.asStateFlow()

  fun recordOpen(articleId: Int) {
    val today = LocalDate.now()
    val key = keyFor(today)
    val existing = preferences.getStringSet(key, emptySet()).orEmpty().toMutableSet()
    if (!existing.add(articleId.toString())) return
    preferences.edit().putStringSet(key, existing).apply()
    prune(today)
    mutableSnapshot.value = computeSnapshot()
  }

  private fun computeSnapshot(): ReadingJournalSnapshot {
    val today = LocalDate.now()
    val todayCount = preferences.getStringSet(keyFor(today), emptySet()).orEmpty().size
    var streak = 0
    var cursor = today
    while (preferences.getStringSet(keyFor(cursor), emptySet()).orEmpty().isNotEmpty()) {
      streak += 1
      cursor = cursor.minusDays(1)
      if (streak > 3650) break
    }
    return ReadingJournalSnapshot(todayCount = todayCount, streakDays = streak)
  }

  private fun prune(today: LocalDate) {
    val cutoff = today.minusDays(90)
    val stale = preferences.all.keys.filter { key ->
      key.startsWith(KEY_PREFIX) && runCatching {
        LocalDate.parse(key.removePrefix(KEY_PREFIX), DATE_FORMAT).isBefore(cutoff)
      }.getOrDefault(false)
    }
    if (stale.isEmpty()) return
    preferences.edit().apply { stale.forEach { remove(it) } }.apply()
  }

  private fun keyFor(date: LocalDate): String = KEY_PREFIX + date.format(DATE_FORMAT)

  private companion object {
    const val KEY_PREFIX = "read_ids_"
    val DATE_FORMAT: DateTimeFormatter = DateTimeFormatter.ISO_LOCAL_DATE
  }
}

@HiltViewModel
class ReadingJournalViewModel @Inject constructor(
  private val store: ReadingJournalStore,
) : ViewModel() {
  val snapshot = store.snapshot

  fun recordOpen(articleId: Int) = store.recordOpen(articleId)
}
