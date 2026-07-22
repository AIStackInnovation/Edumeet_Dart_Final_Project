# ============================================================
# EduMeet — ProGuard / R8 keep rules
# ============================================================

# audioplayers (pub.dev) — keep ALL JNI-accessible classes.
# Without these rules R8 strips native method bridges in release
# builds, causing silent playback failures on Android.
-keep class xyz.luan.audioplayers.** { *; }
-keep class xyz.luan.audioplayers.player.** { *; }
-keep interface xyz.luan.audioplayers.** { *; }
-keepclassmembers class xyz.luan.audioplayers.** { *; }

# flutter_webrtc — keep classes accessed reflectively / via JNI.
-keep class com.cloudwebrtc.webrtc.** { *; }
-keep interface com.cloudwebrtc.webrtc.** { *; }

# flutter_animate, provider — no native bridges, keep data classes
# that may be accessed reflectively.
-keepclassmembers class * extends androidx.lifecycle.ViewModel { *; }

# Standard Flutter keep rules (usually added by the Flutter plugin,
# listed here as a safety net).
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keepattributes *Annotation*
-keepattributes Signature
-dontwarn io.flutter.embedding.**
