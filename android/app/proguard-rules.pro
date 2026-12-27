# Keep flutter_local_notifications receivers and Gson serialization intact under R8
-keep class com.dexterous.** { *; }
-keep class com.arise.arise.AriseWidgetProvider { *; }
-dontwarn com.dexterous.**
