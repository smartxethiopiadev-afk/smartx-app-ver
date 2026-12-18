
# ==========================================
# ETHIO CONCEPT CENTER - PROGUARD RULES
# ==========================================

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

# Native JNI Methods
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# PDF Plugin (pdfrx)
-keep class jp.espresso3389.pdfrx.** { *; }

# AndroidX Startup & Lifecycle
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

# Flutter Plugins
-keep class dev.fluttercommunity.** { *; }
-keep class com.llfbandit.** { *; }

# Kotlin Metadata
-keep class kotlin.Metadata { *; }

# AndroidX Keep Annotation
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Annotations & Generics
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions

# Suppress Harmless Warnings
-dontwarn io.flutter.**
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement
-dontwarn com.google.errorprone.annotations.**
