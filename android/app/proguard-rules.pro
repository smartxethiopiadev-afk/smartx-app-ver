# R8 rules for Ethio Concept Center
# Place at: android/app/proguard-rules.pro

-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions

# Preserve native method names for JNI-backed libraries.
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# Preserve members explicitly annotated with AndroidX @Keep.
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# ---------------------------------------------------------------------------
# Entry points & Flutter Embedding (required so launch never crashes)
# ---------------------------------------------------------------------------
-keep class com.ethioconceptcenter.app.MainActivity { *; }
-keep class io.flutter.embedding.android.FlutterActivity { *; }
-keep class io.flutter.embedding.android.FlutterFragmentActivity { *; }
-keep class io.flutter.embedding.engine.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.app.** { *; }
-keep class io.flutter.util.** { *; }

# Flutter PlayStoreDeferredComponentManager optionally references Play Core
-dontwarn com.google.android.play.core.**

# ---------------------------------------------------------------------------
# package:jni / jnigen based plugins (Dart looks Java/Kotlin classes up BY NAME)
# ---------------------------------------------------------------------------
-keep class com.github.dart_lang.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }
-keep class com.llfbandit.app_links.** { *; }

# Kotlin classes that jnigen suspend-function bridges look up by name
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$Failure { *; }
-keep class kotlin.coroutines.Continuation { *; }
-keep class kotlin.coroutines.intrinsics.CoroutineSingletons { *; }
-keep class kotlin.coroutines.intrinsics.IntrinsicsKt { *; }
-keep class kotlinx.coroutines.** { *; }
-keepnames class * extends java.lang.Enum

# AndroidX dynamic/reflection classes used by plugins
-keep class androidx.lifecycle.** { *; }
-keep class androidx.core.content.FileProvider { *; }

# Silence missing-class warnings ONLY from optional Java SSL/annotation libs
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
