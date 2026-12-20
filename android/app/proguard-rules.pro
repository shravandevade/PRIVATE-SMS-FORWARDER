# Keep Flutter embedding & native bridge entrypoints intact
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Keep Android manifest components & JobService
-keep class com.privatesmsforwarder.app.MainActivity { *; }
-keep class com.privatesmsforwarder.app.SmsBroadcastReceiver { *; }
-keep class com.privatesmsforwarder.app.SmsStatusReceiver { *; }
-keep class com.privatesmsforwarder.app.BootReceiver { *; }
-keep class com.privatesmsforwarder.app.ForwardRetryJobService { *; }

# Keep Android framework optional classes referenced safely at runtime
-dontwarn android.hardware.biometrics.**
