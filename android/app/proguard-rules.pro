# TravelGO Release R8/ProGuard Hardening Rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Keep Tink / AndroidX Security crypto classes used by flutter_secure_storage
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn javax.annotation.**

# Ignore optional Flutter Play Store deferred components references when unused
-dontwarn com.google.android.play.core.**

# Strip verbose debug logs in release builds to avoid leaking runtime metadata
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
