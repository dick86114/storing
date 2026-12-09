package com.idickies.storing.di

import android.content.Context
import com.idickies.storing.ApiConfiguration
import com.idickies.storing.auth.DeviceIdentityProvider
import com.idickies.storing.auth.KeystoreSessionStore
import com.idickies.storing.auth.SessionStore
import com.idickies.storing.database.ArticleCacheDatabase
import com.idickies.storing.library.BulkExportDownloader
import com.idickies.storing.library.MediaStoreBulkExportDownloader
import com.idickies.storing.database.ReadingPositionDao
import com.idickies.storing.offline.OfflineArticleDao
import com.idickies.storing.network.AccessTokenInterceptor
import com.idickies.storing.network.ClientHeadersInterceptor
import com.idickies.storing.network.NetworkLogging
import com.idickies.storing.network.SessionRecoveryAuthenticator
import com.idickies.storing.network.ArticleApi
import com.idickies.storing.network.AiApi
import com.idickies.storing.network.MobileAuthApi
import com.idickies.storing.network.MobileCollectApi
import com.idickies.storing.mcp.McpApi
import com.idickies.storing.admin.AdminApi
import com.idickies.storing.network.MobileReleaseApi
import com.idickies.storing.network.WeChatImportApi
import com.idickies.storing.network.WeChatImportNetwork
import dagger.Binds
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import retrofit2.Retrofit
import com.idickies.storing.network.KotlinxSerializationFactory
import javax.inject.Named
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object AppModule {
  @Provides
  @Singleton
  fun provideDeviceIdentityProvider(@ApplicationContext context: Context) = DeviceIdentityProvider(context)

  @Provides
  @Singleton
  fun provideDeviceIdentitySource(provider: DeviceIdentityProvider): com.idickies.storing.auth.DeviceIdentitySource = provider

  @Provides
  @Singleton
  fun provideSessionStore(@ApplicationContext context: Context): SessionStore = KeystoreSessionStore(context)

  @Provides
  @Singleton
  fun provideArticleCacheDatabase(@ApplicationContext context: Context): ArticleCacheDatabase =
    ArticleCacheDatabase.create(context)

  @Provides
  fun provideArticleCacheDao(database: ArticleCacheDatabase) = database.articleCacheDao()

  @Provides
  fun providePendingCollectSubmissionDao(database: ArticleCacheDatabase) = database.pendingCollectSubmissionDao()

  @Provides
  fun providePendingAuthActionDao(database: ArticleCacheDatabase) = database.pendingAuthActionDao()

  @Provides
  fun provideReadingPositionDao(database: ArticleCacheDatabase) = database.readingPositionDao()

  @Provides
  fun provideOfflineArticleDao(database: ArticleCacheDatabase) = database.offlineArticleDao()

  @Provides
  @Singleton
  fun provideJson(): Json = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
  }

  @Provides
  @Singleton
  fun provideOkHttpClient(
    deviceIdentityProvider: DeviceIdentityProvider,
    sessionStore: SessionStore,
    sessionRecoveryAuthenticator: SessionRecoveryAuthenticator,
  ): OkHttpClient =
    OkHttpClient.Builder()
      .addInterceptor(ClientHeadersInterceptor(deviceIdentityProvider))
      .addInterceptor(AccessTokenInterceptor(sessionStore))
      .authenticator(sessionRecoveryAuthenticator)
      .apply {
        // 网络日志拦截器只存在于 debug 源集，release 中该方法返回 null。
        NetworkLogging.interceptor()?.let { addInterceptor(it) }
      }
      .build()

  @Provides
  @Singleton
  fun provideRetrofit(okHttpClient: OkHttpClient, json: Json): Retrofit =
    Retrofit.Builder()
      .baseUrl(ApiConfiguration.baseUrl)
      .client(okHttpClient)
      .addConverterFactory(KotlinxSerializationFactory.create(json))
      .build()

  /**
   * 供更新下载等外部域名使用的客户端：复用同一连接池，但绝不携带
   * Storing 鉴权拦截器与 401 重放 authenticator，杜绝凭证外泄。
   */
  @Provides
  @Singleton
  @Named("external")
  fun provideExternalHttpClient(baseClient: OkHttpClient): OkHttpClient =
    baseClient.newBuilder()
      .authenticator(okhttp3.Authenticator.NONE)
      .build()

  @Provides
  @Singleton
  @Named("wechatImport")
  fun provideWeChatImportHttpClient(baseClient: OkHttpClient): OkHttpClient =
    WeChatImportNetwork.configure(baseClient.newBuilder()).build()

  @Provides
  @Singleton
  @Named("wechatImport")
  fun provideWeChatImportRetrofit(
    @Named("wechatImport") okHttpClient: OkHttpClient,
    json: Json,
  ): Retrofit = Retrofit.Builder()
    .baseUrl(ApiConfiguration.baseUrl)
    .client(okHttpClient)
    .addConverterFactory(KotlinxSerializationFactory.create(json))
    .build()

  @Provides
  @Singleton
  fun provideMobileAuthApi(retrofit: Retrofit): MobileAuthApi = retrofit.create(MobileAuthApi::class.java)

  @Provides
  @Singleton
  fun provideMobileReleaseApi(retrofit: Retrofit): MobileReleaseApi = retrofit.create(MobileReleaseApi::class.java)

  @Provides
  @Singleton
  fun provideArticleApi(retrofit: Retrofit): ArticleApi = retrofit.create(ArticleApi::class.java)

  @Provides
  @Singleton
  fun provideAiApi(retrofit: Retrofit): AiApi = retrofit.create(AiApi::class.java)

  @Provides
  @Singleton
  fun provideMobileCollectApi(retrofit: Retrofit): MobileCollectApi = retrofit.create(MobileCollectApi::class.java)

  @Provides
  @Singleton
  fun provideWeChatImportApi(
    @Named("wechatImport") retrofit: Retrofit,
  ): WeChatImportApi = retrofit.create(WeChatImportApi::class.java)

  @Provides
  @Singleton
  fun provideMcpApi(retrofit: Retrofit): McpApi = retrofit.create(McpApi::class.java)

  @Provides
  @Singleton
  fun provideAdminApi(retrofit: Retrofit): AdminApi = retrofit.create(AdminApi::class.java)
}


@Module
@InstallIn(SingletonComponent::class)
abstract class AuthBindingsModule {
  @Binds
  @Singleton
  abstract fun bindMobileSessionAuthenticator(authRepository: com.idickies.storing.auth.AuthRepository): com.idickies.storing.auth.MobileSessionAuthenticator

  @Binds
  @Singleton
  abstract fun bindAccountLocalCacheCleaner(
    cleaner: com.idickies.storing.auth.RoomAccountLocalCacheCleaner,
  ): com.idickies.storing.auth.AccountLocalCacheCleaner
}

@Module
@InstallIn(SingletonComponent::class)
abstract class LibraryBindingsModule {
  @Binds
  @Singleton
  abstract fun bindBulkExportDownloader(downloader: MediaStoreBulkExportDownloader): BulkExportDownloader
}
