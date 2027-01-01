# ==============================================================================
# R8 & DEX Optimization Rules for Fish Battle Reef (Godot 4.7.2 + AdMob + AGP 9)
# ==============================================================================
# Note: AGP 9 runs R8 in Full Mode by default, which strips default <init>()
# constructors unless explicitly kept via `{ *; }` or `{ <init>(...); }`.
# Never use -repackageclasses or -mergeinterfacesaggressively with Godot/GMS.

# --- Godot 4.7.2 Engine JNI, Expansion Downloader & Custom Plugin Safety ---
-keep class org.godotengine.** { *; }
-keep interface org.godotengine.** { *; }
-keep enum org.godotengine.** { *; }
-keep class com.godot.game.** { *; }
-keep class com.google.android.vending.** { *; }
-keep class com.android.vending.** { *; }

# Preserve runtime annotations (@UsedByGodot) and generic/inner class metadata
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions,RuntimeVisibleAnnotations
-keepclassmembers class * {
    @org.godotengine.godot.plugin.UsedByGodot *;
}

# --- Android Framework Components (explicitly preserve constructors & members) ---
-keep public class * extends android.app.Activity { *; }
-keep public class * extends android.app.Application { *; }
-keep public class * extends android.app.Service { *; }
-keep public class * extends android.content.BroadcastReceiver { *; }
-keep public class * extends android.content.ContentProvider { *; }
-keep public class * extends android.app.AppComponentFactory { *; }
-keep public class * extends androidx.fragment.app.Fragment { *; }
-keep public class * extends androidx.core.content.FileProvider { *; }
-keep class androidx.core.content.FileProvider { *; }
-keep class androidx.core.content.FileProvider$* { *; }

# --- AndroidX Startup, WorkManager, Room, SplashScreen & Lifecycle Safety ---
# Required under AGP 9 R8 Full Mode so RoomDatabase (WorkDatabase_Impl),
# WorkManager initializers/mergers, and SplashScreen never lose <init>()!
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class * extends androidx.startup.Initializer { *; }
-keep class androidx.startup.** { *; }
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class androidx.core.splashscreen.** { *; }
-keep class * extends androidx.versionedparcelable.VersionedParcelable { *; }
-keep class * extends androidx.lifecycle.ViewModel { *; }
-keep class * extends androidx.lifecycle.LifecycleObserver { *; }

# --- Google Mobile Ads (AdMob), Play Services Dynamite & UMP Consent Safety ---
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.gms.dynamite.** { *; }
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.android.ump.** { *; }
-keepclassmembers class * extends com.google.android.gms.ads.AdListener { *; }
-keepclassmembers class * extends com.google.android.gms.ads.FullScreenContentCallback { *; }

# Keep R class resource IDs intact for any dynamic reflection lookup
-keepclassmembers class **.R$* {
    public static <fields>;
}

# Silence harmless R8 warnings from optional third-party / Godot reflection stubs
-dontwarn org.godotengine.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.ump.**
-dontwarn com.google.android.vending.**
-dontwarn com.android.vending.**
-dontwarn androidx.**
-dontwarn kotlin.**
-dontwarn kotlinx.**
-dontwarn java.lang.invoke.**
-dontwarn javax.annotation.**
