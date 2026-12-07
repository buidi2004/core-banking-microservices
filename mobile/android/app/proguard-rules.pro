# ==============================================================================
# Sen Hong Bank - ProGuard / R8 Rules for Release Build
# Chống R8 strip nhầm thư viện eKYC Biometric, Camera, NFC & ML Kit
# ==============================================================================

# 1. Google ML Kit Face Detection & Vision (giữ consumer rules của AAR, không keep toàn bộ)
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**

# 2. Camera & CameraX (giữ consumer rules của AAR)
-dontwarn androidx.camera.**

# 2.5 Native Sen Hong eKYC SDK (NFC + CameraX + Attestation)
-keep class com.senhong.ekyc_sdk.** { *; }
-dontwarn com.senhong.ekyc_sdk.**

# 3. NFC & ICAO 9303 — flutter_nfc_kit (ReaderMode/ISO-DEP) + flutter_cccd_vn
#    (Dart-side dmrtd fork, phần native chỉ là bridge: giữ nguyên plugin class)
-keep class im.nfc.flutter_nfc_kit.** { *; }
-dontwarn im.nfc.flutter_nfc_kit.**
# Dự phòng cho luồng JMRTD/SCUBA nếu sau này thêm AAR native đọc chip
-keep class net.sf.scuba.** { *; }
-keep class org.jmrtd.** { *; }
-dontwarn net.sf.scuba.**
-dontwarn org.jmrtd.**

# 4. Bouncy Castle Cryptography (chỉ giữ JCE Provider/PACE/BAC cần cho JMRTD, cho R8 cắt phần thừa)
-keep class org.bouncycastle.jce.provider.BouncyCastleProvider { *; }
-keep class org.bouncycastle.jcajce.provider.** { *; }
-keep class org.bouncycastle.jce.spec.** { *; }
-keep class org.bouncycastle.jce.interfaces.** { *; }
-keep class org.bouncycastle.crypto.** { *; }
-keep class org.bouncycastle.asn1.** { *; }
-keep class org.bouncycastle.math.** { *; }
-keep class org.bouncycastle.util.** { *; }
-dontwarn org.bouncycastle.**

# 5. Flutter Platform Channels & Plugins
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }

# 6. Google Play Core & Deferred Components (R8 missing classes)
-dontwarn com.google.android.play.core.**
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

