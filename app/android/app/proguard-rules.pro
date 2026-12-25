# R8 rules for the release build. Flutter's own rules are added by the Flutter
# Gradle plugin. Most plugins here ship consumer rules; these are the extras.

# flutter_local_notifications serialises scheduled notifications with Gson and
# reflection; keep its model classes so scheduled reminders survive minification.
-keep class com.dexterous.** { *; }

# Play Billing (in_app_purchase_android) and Google sign-in (Credential Manager,
# Play services) ship consumer rules. Keep annotations and signatures that
# reflection-based libraries read.
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod

# Flutter embeds deferred-component hooks that reference Play Core, which this
# app does not use.
-dontwarn com.google.android.play.core.**

# Firebase Crashlytics ships its own consumer rules. Keep file names and line
# numbers so the stack traces in crash reports can be read once deobfuscated.
-keepattributes SourceFile, LineNumberTable
