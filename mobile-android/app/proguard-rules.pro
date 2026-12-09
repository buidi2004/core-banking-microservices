# ProGuard / R8 rules for Sen Hong Bank Android Native
-keepattributes Signature, InnerClasses, EnclosingMethod
-keepattributes *Annotation*

# Kotlinx Serialization
-keepattributes RuntimeVisibleAnnotations
-keepclassmembers class * {
    @kotlinx.serialization.SerialName <fields>;
}
-keep,includedescriptorclasses class com.senhong.bank.**$$serializer { *; }
-keepclassmembers class com.senhong.bank.** {
    *** Companion;
}

# Retrofit / OkHttp
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn retrofit2.**
-keepclassmembers,allowshrinking,allowobfuscation interface * {
    @retrofit2.http.* <methods>;
}

# NFC ICAO 9303 JMRTD / SCUBA / BouncyCastle
-dontwarn org.jmrtd.**
-dontwarn net.sf.scuba.**
-dontwarn org.bouncycastle.**
-dontwarn javax.naming.**
-dontwarn java.awt.**
-keep class org.jmrtd.** { *; }
-keep class net.sf.scuba.** { *; }
-keep class org.bouncycastle.jcajce.provider.** { *; }
-keep class org.bouncycastle.jce.provider.BouncyCastleProvider { *; }

# CameraX / Camera2 / QuirkSettings / ML Kit Vision / Native eKYC SDK (anti-R8 stripping)
-dontwarn androidx.camera.**
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**
-keep class androidx.camera.camera2.** { *; }
-keep class androidx.camera.core.** { *; }
-keep class androidx.camera.lifecycle.** { *; }
-keep class androidx.camera.view.** { *; }
-keep class androidx.camera.core.impl.MetadataHolderService { *; }
-keep class androidx.camera.core.impl.QuirkSettings* { *; }
-keep class * implements androidx.camera.core.CameraXConfig$Provider { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.senhong.ekyc_sdk.** { *; }
-dontwarn com.senhong.ekyc_sdk.**
