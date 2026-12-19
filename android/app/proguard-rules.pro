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
# package:jni / jnigen based plugins (JniPlugin + JniFlutterPlugin are in your
# GeneratedPluginRegistrant). Dart looks Java/Kotlin classes up BY NAME, so R8
# must not rename or remove them -> otherwise app crashes right at launch.
# ---------------------------------------------------------------------------
-keep class com.github.dart_lang.** { *; }

# Flutter embedding + the activity chain (fixes: ClassNotFoundException
# io.flutter.embedding.android.FlutterFragmentActivity when MainActivity starts)
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.ethioconceptcenter.app.MainActivity { *; }
-keep class androidx.fragment.app.FragmentActivity { *; }
-keep class androidx.activity.ComponentActivity { *; }
-dontwarn io.flutter.embedding.**
-keep class dev.fluttercommunity.plus.** { *; }

# Kotlin classes that jnigen suspend-function bridges look up by name
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$Failure { *; }
-keep class kotlin.coroutines.Continuation { *; }
-keep class kotlin.coroutines.intrinsics.CoroutineSingletons { *; }
-keep class kotlin.coroutines.intrinsics.IntrinsicsKt { *; }

# Silence missing-class warnings from optional dependencies
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**


# ---------------------------------------------------------------------------
# Play Console "DEX code optimization": raise obfuscation/optimization share.
# Everything above that is -keep'd stays untouched; the rest is renamed and
# moved into one package.
# ---------------------------------------------------------------------------
-allowaccessmodification
-repackageclasses ''
