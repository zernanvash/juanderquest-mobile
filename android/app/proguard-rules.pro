# Plan 130 WP-1: keep the Media3 classes TrailVlogCompilerBridge uses intact in release builds.
# (The v0.4.9 SAVE MP4 crash itself was a version mismatch: the app compiled against Media3 1.4.1
# while a plugin pulled 1.9.0 into the APK, so OverlayEffect.<init>(ImmutableList) did not exist.
# build.gradle.kts now declares 1.9.0.)
-keep class androidx.media3.transformer.** { *; }
-keep class androidx.media3.effect.** { *; }
-keep class androidx.media3.common.** { *; }
-keep class dev.zernanvash.juanderquest.TrailVlogCompilerBridge { *; }
-keep class dev.zernanvash.juanderquest.TrailVlogCompilerBridge$* { *; }
