/// Locked MethodChannel and EventChannel identifiers for the native `ekyc_sdk` plugin.
///
/// Locked at Gate 0 so AI-1 (NFC & PKI) and AI-2 (Camera & Anti-Injection)
/// can develop in parallel without modifying plugin channel registration.
abstract final class EkycSdkChannels {
  static const String nfcMethod = 'com.senhong.ekyc/nfc';
  static const String nfcProgressEvent = 'com.senhong.ekyc/nfc_progress';

  static const String cameraMethod = 'com.senhong.ekyc/camera';
  static const String cameraEvent = 'com.senhong.ekyc/camera_events';

  static const String cardScannerMethod = 'com.senhong.ekyc/card_scanner';
  static const String cardScannerEvent = 'com.senhong.ekyc/card_scanner_events';
}
