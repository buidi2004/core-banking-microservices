import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('EkycSdkChannels locks native NFC and Camera channel names', () {
    expect(EkycSdkChannels.nfcMethod, equals('com.senhong.ekyc/nfc'));
    expect(
      EkycSdkChannels.nfcProgressEvent,
      equals('com.senhong.ekyc/nfc_progress'),
    );
    expect(EkycSdkChannels.cameraMethod, equals('com.senhong.ekyc/camera'));
    expect(
      EkycSdkChannels.cameraEvent,
      equals('com.senhong.ekyc/camera_events'),
    );
  });
}
