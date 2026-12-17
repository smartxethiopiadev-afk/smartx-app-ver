# Flutter Core & Embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }
-keep class * extends io.flutter.embedding.android.FlutterActivity { *; }
-keep class * extends io.flutter.embedding.android.FlutterFragmentActivity { *; }
-keep class * implements io.flutter.embedding.engine.plugins.FlutterPlugin { *; }
-keep class com.ethioconceptcenter.app.** { *; }

# Keep ALL Native JNI methods (pdfrx, media, etc.)
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
-keep class jp.espresso3389.pdfrx.** { *; }

# AndroidX Startup, Lifecycle, Activity, Fragment & Window (Prevents Startup Crash)
-keep class * extends androidx.startup.Initializer {
    public <init>(...);
    *;
}
-keep class androidx.startup.** { *; }
-keep class androidx.core.app.CoreComponentFactory { *; }
-keep class androidx.fragment.app.** { *; }
-keep class androidx.activity.** { *; }
-keep class androidx.lifecycle.** { *; }
-keep class androidx.savedstate.** { *; }
-keep class androidx.window.** { *; }

# Plugins & Reflection
-keep class dev.fluttercommunity.** { *; }
-keep class com.llfbandit.** { *; }
-keep class kotlin.Metadata { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Keep Annotations & Generics for JSON / Supabase
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions

# Suppress harmless warnings from third-party libraries
-dontwarn io.flutter.**
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement
-dontwarn com.google.errorprone.annotations.**