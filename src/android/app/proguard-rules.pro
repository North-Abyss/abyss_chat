# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# WebRTC (peerdart & flutter_webrtc)
-keep class org.webrtc.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }

# Mobile Scanner (CameraX)
-keep class androidx.camera.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }

# Notifications
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# File Picker
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# Super Clipboard / Desktop Drop
-keep class com.superlist.super_clipboard.** { *; }

# Keep common serialization classes that might use reflection
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# Preserve JNI boundary methods
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# Ensure R8 does not strip enum values which are heavily used in Flutter plugin boundaries
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Ignore missing classes from Google Play SplitCompat which Flutter engine references
-dontwarn com.google.android.play.core.**
