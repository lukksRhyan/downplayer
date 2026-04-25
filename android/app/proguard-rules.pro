# Mantém o JNA (Ponte de comunicação nativa) a salvo
-keep class com.sun.jna.** { *; }
-keepclassmembers class * implements com.sun.jna.Library {
    public <methods>;
}

# Mantém as classes do yt-dlp e do FFmpeg intactas
-keep class com.yausername.youtubedl_android.** { *; }
-keep class com.yausername.ffmpeg.** { *; }
-keep class io.github.junkfood02.youtubedl_android.** { *; }

# Coroutines
-keepnames class kotlinx.coroutines.internal.MainDispatcherFactory {}
-keepnames class kotlinx.coroutines.CoroutineExceptionHandler {}