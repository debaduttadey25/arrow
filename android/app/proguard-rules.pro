# Arrow Escape release shrinker rules.
# Flutter, AdMob and Play Billing ship their own consumer rules; these keep
# plugin entry points that are created reflectively and prevent noisy warnings.

-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Google Play Billing
-dontwarn com.android.billingclient.**
-keep class com.android.billingclient.** { *; }

# Google Mobile Ads
-keep class com.google.android.gms.ads.** { *; }
-dontwarn com.google.android.gms.**

# Flutter engine's deferred-components support references Play Core classes
# that are not bundled when deferred components are unused (R8 otherwise fails).
-dontwarn com.google.android.play.core.**

# WorkManager (pulled in transitively by google_mobile_ads) creates its Room
# database reflectively via androidx.startup.InitializationProvider. AGP 9's
# strict R8 full mode otherwise strips WorkDatabase_Impl's no-arg constructor,
# making every release build crash on launch before Flutter starts.
# See googleads-mobile-flutter#1532 / flutter/flutter#189508.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }

# Hive / protobuf-lite style reflection used by plugins
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
