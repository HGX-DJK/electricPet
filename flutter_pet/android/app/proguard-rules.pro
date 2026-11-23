# Keep Poko native classes, channels, services, and widget provider
-keep class com.electricpet.poko.** { *; }

# Keep Flutter plugin & app wrappers
# Note: Do NOT wildcard-keep `io.flutter.embedding.**`, because that forces R8
# to retain optional Play Store deferred-components classes referencing
# `com.google.android.play.core.*`. Flutter's Gradle plugin ships its own
# consumer ProGuard rules for the embedding runtime.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }

# Silence missing-class warnings from Flutter's optional Play Store split /
# deferred-components classes (unused by this app).
-dontwarn com.google.android.play.core.**
