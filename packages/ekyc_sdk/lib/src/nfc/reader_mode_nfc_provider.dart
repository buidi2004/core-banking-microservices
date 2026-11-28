import 'package:flutter/foundation.dart';
import 'package:flutter_cccd_vn/cccd_vietnam.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:logging/logging.dart';

/// ComProvider mở phiên NFC với **Android ReaderMode flags đầy đủ**.
///
/// Vì sao không dùng [NfcProvider] mặc định: bản `poll()` của nó không truyền
/// `androidReaderModeFlags`, nên Android `enableReaderMode` thiếu cờ
/// `FLAG_READER_SKIP_NDEF_CHECK` — hệ điều hành vẫn tự chạy NDEF discovery
/// (chậm hơn ~500ms và có thể đẩy intent NDEF làm đứt phiên đọc chip).
///
/// Flags áp dụng (bitwise OR, chuẩn NfcAdapter của Android):
///  - `0x80`  FLAG_READER_SKIP_NDEF_CHECK — bỏ NDEF discovery
///  - `0x100` FLAG_READER_NO_PLATFORM_SOUNDS — không beep/vibrate của OS
///  - `0x1|0x2` FLAG_READER_A/B — chỉ polling ISO-DEP (CCCD là ISO 14443-4)
class ReaderModeNfcProvider extends ComProvider {
  static final _log = Logger('ekyc.nfc.reader_mode');

  static const int flagReaderA = 0x1;
  static const int flagReaderB = 0x2;
  static const int flagReaderF = 0x4;
  static const int flagReaderV = 0x8;
  static const int flagSkipNdefCheck = 0x80;
  static const int flagNoPlatformSounds = 0x100;

  /// Khoảng trễ watchdog kiểm tra thẻ của Android (`EXTRA_READER_PRESENCE_CHECK_DELAY`).
  /// Mức 1200ms tương thích ổn định với cả Samsung S.LSI / NXP HAL lẫn Xiaomi/OPPO,
  /// đủ rộng để không cắt ngang bước tính toán ECDH PACE (~200-400ms).
  static const Duration defaultPresenceCheckDelay =
      Duration(milliseconds: 1200);

  /// Khoảng nghỉ ngắn sau khi `poll()` vừa phát hiện thẻ ở rìa trường sóng (~2-3cm)
  /// để tay người dùng áp phẳng thẻ vào lưng máy trước khi gửi APDU đầu tiên (`isoDep.connect()`).
  static const Duration defaultPostPollSettleDelay =
      Duration(milliseconds: 65);

  /// Timeout cho một lệnh APDU đơn lẻ (`IsoDep.setTimeout`), tách biệt với
  /// thời gian chờ chạm thẻ ban đầu để không làm treo luồng NFC 30s khi nhiễu sóng.
  static const Duration defaultTransceiveTimeout =
      Duration(milliseconds: 2500);

  /// Timeout chờ bắt lại sóng khi tự động thử lại giữa phiên đọc.
  static const Duration defaultReconnectPollTimeout = Duration(seconds: 4);

  Duration timeout;
  final Duration transceiveTimeout;
  final Duration reconnectPollTimeout;
  final Duration postPollSettleDelay;
  final void Function()? onReconnectPoll;
  final void Function()? onTagDetected;
  NFCTag? _tag;
  bool _sessionActive = false;
  int _connectAttempts = 0;
  int _transceiveCount = 0;
  final String? iosAlertMessage;

  ReaderModeNfcProvider({
    this.iosAlertMessage,
    Duration? operationTimeout,
    Duration? transceiveTimeout,
    Duration? reconnectPollTimeout,
    Duration? postPollSettleDelay,
    this.onReconnectPoll,
    this.onTagDetected,
  })  : timeout = operationTimeout ?? const Duration(seconds: 25),
        transceiveTimeout = transceiveTimeout ?? defaultTransceiveTimeout,
        reconnectPollTimeout =
            reconnectPollTimeout ?? defaultReconnectPollTimeout,
        postPollSettleDelay =
            postPollSettleDelay ?? defaultPostPollSettleDelay,
        super(_log);

  @override
  Future<void> connect() async {
    if (isConnected()) return;
    final isReconnect = _connectAttempts > 0;
    _connectAttempts++;
    _transceiveCount = 0;
    final effectivePollTimeout = isReconnect ? reconnectPollTimeout : timeout;
    if (isReconnect) {
      onReconnectPoll?.call();
    }

    // Luôn dọn sạch phiên ReaderMode và TimerTask cũ trong FlutterNfcKitPlugin.kt
    // trước khi mở poll mới (khắc phục lỗi TimerTask cũ chưa hủy tự gọi
    // disableReaderMode cắt ngang phiên quét mới trên Android).
    try {
      await FlutterNfcKit.finish();
    } catch (_) {}

    try {
      if (kDebugMode) {
        debugPrint(
          '[SEN HỒNG NFC] Bắt đầu bật ReaderMode (reconnect=$isReconnect): '
          'pollTimeout=${effectivePollTimeout.inSeconds}s, '
          'presenceDelay=${defaultPresenceCheckDelay.inMilliseconds}ms',
        );
      }
      _sessionActive = true;
      // Bật đủ readIso14443A/B + readIso18092 (NFC-F) + readIso15693 (NFC-V)
      // để khắc phục lỗi firmware NFC Samsung Galaxy (flutter_nfc_kit issue #190)
      // không nhận thẻ ISO-DEP nếu tắt cờ NFC-F/V.
      // Giữ androidPlatformSound: true để máy Samsung phát âm/rung ngay khoảnh khắc
      // bắt trúng ăng-ten, giúp người dùng biết giữ nguyên vị trí thẻ.
      _tag = await FlutterNfcKit.poll(
        timeout: effectivePollTimeout,
        iosAlertMessage:
            iosAlertMessage ?? 'Đưa thẻ CCCD vào sát mặt lưng điện thoại',
        androidPlatformSound: true,
        androidCheckNDEF: false,
        androidReaderModeFlags: flagReaderA |
            flagReaderB |
            flagReaderF |
            flagReaderV |
            flagSkipNdefCheck,
        readIso14443A: true,
        readIso14443B: true,
        readIso18092: true,
        readIso15693: true,
        extraReaderPresenceCheckDelay: defaultPresenceCheckDelay,
      );
      if (kDebugMode) {
        debugPrint(
            '[SEN HỒNG NFC] Đã bắt được sóng NFC! Tag ID=${_tag?.id}, Type=${_tag?.type}, Standard=${_tag?.standard}');
      }
      final standard = _tag!.standard.toLowerCase();
      final isIsoDep = _tag!.type == NFCTagType.iso7816 ||
          standard.contains('14443-4') ||
          standard.contains('iso-dep') ||
          _tag!.type == NFCTagType.mifare_desfire;
      if (!isIsoDep) {
        _log.info(
            'Bỏ qua thẻ không phải ISO-7816: ${_tag!.type}, standard: ${_tag!.standard}');
        await disconnect();
        throw const ComProviderError('Thẻ không phải ISO 7816 (CCCD gắn chip)');
      }

      onTagDetected?.call();

      // Chờ 65ms để thẻ áp phẳng hoàn toàn vào mặt lưng điện thoại trước khi
      // lệnh transceive đầu tiên gọi IsoDep.connect().
      if (postPollSettleDelay > Duration.zero) {
        await Future<void>.delayed(postPollSettleDelay);
      }
    } on ComProviderError {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SEN HỒNG NFC] Lỗi khi kết nối thẻ: $e');
      }
      throw ComProviderError(e.toString());
    }
  }

  @override
  Future<void> disconnect() async {
    final hadSession = _sessionActive || _tag != null;
    _tag = null;
    _sessionActive = false;
    _transceiveCount = 0;
    if (!hadSession) return;
    if (kDebugMode) {
      debugPrint('[SEN HỒNG NFC] Đóng phiên kết nối thẻ NFC');
    }
    try {
      await FlutterNfcKit.finish();
    } catch (e) {
      throw ComProviderError(e.toString());
    }
  }

  @override
  bool isConnected() => _tag != null;

  @override
  Future<Uint8List> transceive(Uint8List data, {Duration? timeout}) async {
    final apduIndex = ++_transceiveCount;
    // Ở 3 lệnh APDU đầu tiên (lúc IsoDep.connect() vừa khởi tạo và tay người dùng
    // đang ổn định vị trí thẻ), cho phép thử lại tại chỗ tối đa 2 lần (cách nhau 45ms)
    // nếu gặp lỗi sóng thoáng qua, tránh hủy cả phiên ReaderMode.
    final maxInPlaceRetries = apduIndex <= 3 ? 2 : 1;
    for (var attempt = 0; attempt <= maxInPlaceRetries; attempt++) {
      try {
        return await FlutterNfcKit.transceive(
          data,
          timeout: timeout ?? transceiveTimeout,
        );
      } catch (e) {
        final msg = e.toString().toLowerCase();
        final isTransientComm = msg.contains('communication error') ||
            msg.contains('500') ||
            msg.contains('transceive');
        if (attempt < maxInPlaceRetries && isTransientComm && isConnected()) {
          if (kDebugMode) {
            debugPrint(
              '[SEN HỒNG NFC] Nhiễu sóng thoáng qua ở APDU #$apduIndex '
              '(thử lại tại chỗ ${attempt + 1}/$maxInPlaceRetries): $e',
            );
          }
          await Future<void>.delayed(const Duration(milliseconds: 45));
          continue;
        }
        if (kDebugMode) {
          debugPrint('[SEN HỒNG NFC] Lỗi APDU transceive (#$apduIndex): $e');
        }
        throw ComProviderError(e.toString());
      }
    }
    throw const ComProviderError('APDU transceive retry exhausted');
  }
}
