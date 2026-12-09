# 乾坤戒 Android Release 混淆 / 压缩规则
# 依赖栈：kotlinx.serialization + Retrofit + OkHttp + Room + Hilt + WorkManager + Coil3 + ZXing + Biometric

-keepattributes *Annotation*, InnerClasses, Signature, Exceptions, SourceFile, LineNumberTable
-keepattributes RuntimeVisibleAnnotations, RuntimeVisibleParameterAnnotations

# ---- Kotlinx Serialization ----
-keepclassmembers class **$$serializer { *; }
-keepclasseswithmembers class com.idickies.storing.** {
  kotlinx.serialization.KSerializer serializer(...);
}
-keepclassmembers class com.idickies.storing.** {
  *** Companion;
}
-keepclasseswithmembers class com.idickies.storing.** {
  *** Companion;
}
-keep @kotlinx.serialization.Serializable class * { *; }
-keepclassmembers @kotlinx.serialization.Serializable class * { *; }
-dontnote kotlinx.serialization.**

# ---- Retrofit ----
-keep,allowobfuscation,allowshrinking interface retrofit2.Call
-keep,allowobfuscation,allowshrinking class retrofit2.Response
-keep,allowobfuscation,allowshrinking class kotlin.coroutines.Continuation
# Retrofit 通过反射读取接口上的注解与泛型签名
-keep interface com.idickies.storing.network.** { *; }
-keepclassmembers,allowshrinking,allowobfuscation interface * {
  @retrofit2.http.* <methods>;
}

# ---- OkHttp / kotlinx ----
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# ---- Room ----
-keep class * extends androidx.room.RoomDatabase { *; }
-keep @androidx.room.Entity class * { *; }
-keep @androidx.room.Dao interface * { *; }
-dontwarn androidx.room.paging.**

# ---- Hilt / Dagger ----
-keep class dagger.hilt.** { *; }
-keep class javax.inject.** { *; }
-dontwarn dagger.hilt.**
-dontwarn javax.inject.**
-keep class javax.inject.** { *; }
-keep class * extends dagger.hilt.android.internal.managers.ViewComponentManager$FragmentContextWrapper

# ---- WorkManager ----
-keep class * extends androidx.work.ListenableWorker { *; }
-keep class * extends androidx.work.Worker
-keep class * extends androidx.work.CoroutineWorker
-keep class androidx.work.impl.WorkManagerInitializer { *; }
-dontwarn androidx.work.**

# ---- Coil 3 ----
-keep class coil3.** { *; }
-dontwarn coil3.**

# ---- ZXing ----
-keep class com.google.zxing.** { *; }
-dontwarn com.google.zxing.**

# ---- AndroidX Biometric ----
-keep class androidx.biometric.** { *; }

# ---- App entry points / models referenced by manifest or reflection ----
-keep class com.idickies.storing.MainActivity { *; }
-keep class com.idickies.storing.ShareReceiverActivity { *; }
-keep class com.idickies.storing.QiankunjieApplication { *; }
-keep class com.idickies.storing.database.** { *; }
