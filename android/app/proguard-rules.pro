# ==============================================================================
# R8 DEX Size & Bytecode Optimizations
# ==============================================================================
-allowaccessmodification
-repackageclasses 'o'

# Strip verbose/debug/info Log calls & string formatting overhead from release DEX
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# Preserve stack trace metadata for Firebase Crashlytics & generic reflection
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,SourceFile,LineNumberTable

# ==============================================================================
# AndroidX Room / WorkManager (minimal constructor-only keeps under R8 Full Mode)
# ==============================================================================
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class androidx.work.impl.WorkDatabase_Impl {
    <init>();
}
-keep class * extends androidx.work.InputMerger {
    <init>();
}

# Preserve @Keep-annotated classes and their constructors/members under R8 Full Mode
# (play-services-basement only keeps class names without members).
-keep @androidx.annotation.Keep class * { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# ==============================================================================
# Firebase (explicit constructors required under R8 Full Mode; firebase-components
# 18.0.0 omits `{ <init>(); }` in its consumer rules, breaking Crashlytics/Installations)
# ==============================================================================
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
    public java.util.List getComponents();
}

# ==============================================================================
# flutter_local_notifications (Gson serializes/deserializes scheduled payloads)
# ==============================================================================
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }

# ==============================================================================
# Pangle Mediation Adapter (pag-sdk AAR already ships its own consumer rules)
# ==============================================================================
-keep class com.pgl.sys.ces.* { *; }
-keep class com.google.ads.mediation.pangle.** { *; }
-dontwarn com.bytedance.sdk.**

# ==============================================================================
# Unity Ads (exact rules replacing ignored unity-ads consumer rules, using
# standard Protobuf-Lite field-only retention instead of blanket protobuf keep)
# ==============================================================================
-keepattributes JavascriptInterface
-keep class android.webkit.JavascriptInterface { *; }
-keep class com.unity3d.ads.** { *; }
-keep class com.unity3d.services.** { *; }
-keep class com.google.android.gms.ads.initialization.** { *; }
-keep class com.google.android.gms.ads.MobileAds { *; }
-keep public class com.android.billingclient.api.* { public *; }

# Official Protobuf-Lite reflection keep rule (allows R8 to shrink unused proto methods)
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite {
    <fields>;
}
-keepclassmembers class gatewayprotocol.v1.** {
    <fields>;
}

-dontwarn com.google.ads.mediation.admob.*
-dontwarn com.google.android.gms.ads.**
-dontwarn android.adservices.**
-dontwarn com.google.android.gms.appset.*
-dontwarn com.google.android.gms.tasks.*
-dontwarn com.android.installreferrer.api.*
