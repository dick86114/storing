package com.idickies.storing.auth

import com.idickies.storing.database.ArticleCacheDao
import com.idickies.storing.database.ReadingPositionDao
import javax.inject.Inject
import javax.inject.Singleton

/** 退出登录时清理本地账号相关缓存，确保换号不串数据。 */
interface AccountLocalCacheCleaner {
  suspend fun clear(userId: Int?)
}

object NoopAccountLocalCacheCleaner : AccountLocalCacheCleaner {
  override suspend fun clear(userId: Int?) = Unit
}

@Singleton
class RoomAccountLocalCacheCleaner @Inject constructor(
  private val articleCacheDao: ArticleCacheDao,
  private val readingPositionDao: ReadingPositionDao,
) : AccountLocalCacheCleaner {
  override suspend fun clear(userId: Int?) {
    userId?.let { articleCacheDao.clearUser(it) }
    readingPositionDao.clearAll()
  }
}
