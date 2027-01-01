# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_local_notifications / alarm_controller receivers
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.muciriz.** { *; }

# Suppress missing Play Core deferred component warnings during R8 minification
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
