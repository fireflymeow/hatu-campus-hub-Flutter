# Strip verbose and debug logs in Release builds.
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
}

# Keep Flutter embedding and plugin registration.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_inappwebview and WebView JavaScript interfaces/callbacks.
-keep class com.pichillilorenzo.flutter_inappwebview_android.** { *; }
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keepattributes *Annotation*,JavascriptInterface,Signature,InnerClasses,EnclosingMethod

# Keep flutter_secure_storage and Google Tink cryptography primitives.
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-keep class androidx.security.crypto.** { *; }

# Keep Flutter Community Plus plugins (android_intent_plus, package_info_plus).
-keep class dev.fluttercommunity.plus.** { *; }

# Keep JNI and SQLite native bridges (drift / sqlite3_flutter_libs).
-keep class com.github.dart_lang.jni.** { *; }
-keep class eu.simonbinder.sqlite3_flutter_libs.** { *; }

# Suppress benign warnings for optional compile-time or JVM-only references.
-dontwarn androidx.**
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.j2objc.annotations.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn java.awt.**
-dontwarn javax.annotation.**
-dontwarn javax.naming.**
-dontwarn javax.swing.**
-dontwarn sun.misc.Unsafe
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn com.google.android.play.core.**
-dontwarn org.webkit.**
-dontwarn kotlin.annotations.jvm.**
-dontwarn org.jetbrains.annotations.**
