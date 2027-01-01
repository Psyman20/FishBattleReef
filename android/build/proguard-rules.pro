# ==============================================================================
# R8 Full Mode & DEX Optimization Rules for Fish Battle Reef (Godot 4.7.2 + AdMob)
# ==============================================================================

# --- Aggressive R8 DEX Optimization ---
-optimizationpasses 5
-allowaccessmodification
-repackageclasses 'o'
-mergeinterfacesaggressively

# Strip verbose debug/info logging calls from release DEX bytecode
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# --- Godot 4.7.2 Engine JNI & Plugin Reflection Safety ---
# Native libgodot_android.so invokes Godot Java classes, fields & methods via JNI.
-keep class org.godotengine.godot.** { *; }
-keep interface org.godotengine.godot.** { *; }
-keep enum org.godotengine.godot.** { *; }
-keep class com.godot.game.** { *; }

# Keep every method annotated with @UsedByGodot in any plugin class
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclassmembers class * {
    @org.godotengine.godot.plugin.UsedByGodot *;
}

# Keep Android Activity / Service / Provider / BroadcastReceiver components
-keep public class * extends android.app.Activity
-keep public class * extends android.app.Application
-keep public class * extends android.app.Service
-keep public class * extends android.content.BroadcastReceiver
-keep public class * extends android.content.ContentProvider

# --- Google Mobile Ads (AdMob) & UMP Consent SDK Safety ---
-keep class com.google.android.gms.ads.** { public *; }
-keep class com.google.android.ump.** { public *; }
-keepclassmembers class * extends com.google.android.gms.ads.AdListener { *; }
-keepclassmembers class * extends com.google.android.gms.ads.FullScreenContentCallback { *; }

# Silence harmless R8 warnings from optional third-party / Godot reflection stubs
-dontwarn org.godotengine.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.ump.**
-dontwarn androidx.**
-dontwarn kotlin.**
-dontwarn kotlinx.**
-dontwarn java.lang.invoke.**
-dontwarn javax.annotation.**
