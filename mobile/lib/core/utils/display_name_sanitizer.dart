/// Chuẩn hóa họ tên hiển thị trên Trang chủ & Hồ sơ, loại bỏ rác nhãn OCR
/// (vd: "Full nane, BÙI VĂN DĨ, Ngly sinhi Dat...") nếu đã lỡ lưu từ phiên bản cũ.
class DisplayNameSanitizer {
  DisplayNameSanitizer._();

  static final RegExp _ocrNoiseCheck = RegExp(
    r'(full\s*na[mnr]e?|họ\s*,?\s*chữ\s*đệm|họ\s*và\s*tên|ng[àaăâl]{1,3}y?\s*sinh\w*|date\s*of\s*b|giới\s*tính|quốc\s*tịch|nationality|place\s*of)',
    caseSensitive: false,
  );

  static final RegExp _labelOnlyFragment = RegExp(
    r'^(?:họ\s*,?\s*chữ\s*đệm(?:\s*và\s*tên(?:\s*khai\s*sinh)?)?|họ\s*và\s*tên|full\s*na[mnr]e?|ng[àaăâl]{1,3}y?\s*sinh\w*(?:\s+dat\w*)?|date\s*of(?:\s*bi[r]?th)?|dat[e]?\.\.+|sex|giới\s*tính|nationality|quốc\s*tịch|place\s*of\s*\w*)$',
    caseSensitive: false,
  );

  static final RegExp _leadingLabelStrip = RegExp(
    r'^(?:(?:họ\s*,?\s*chữ\s*đệm(?:\s*và\s*tên(?:\s*khai\s*sinh)?)?|họ\s*và\s*tên|full\s*na[mnr]e?)\s*[:\/\-]*\s*)+',
    caseSensitive: false,
  );

  static final RegExp _trailingLabelStrip = RegExp(
    r'[,;\s\/\-]*(?:ng[àaăâl]{1,3}y?\s*sinh\w*|date\s*of(?:\s*bi[r]?th)?|dat[e]?\.\.+|giới\s*tính|sex).*$',
    caseSensitive: false,
  );

  /// Trả về tên người dùng sạch để hiển thị trên Home & Profile.
  static String clean(String? raw) {
    if (raw == null) return '';
    final trimmed = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (trimmed.isEmpty) return '';

    if (!_ocrNoiseCheck.hasMatch(trimmed)) {
      return trimmed;
    }

    final segments = trimmed.split(RegExp(r'[,;|\n]+'));
    final kept = <String>[];
    for (var part in segments) {
      part = part
          .replaceFirst(_leadingLabelStrip, '')
          .replaceFirst(_trailingLabelStrip, '')
          .replaceAll(RegExp(r'^[:\/\-.\s]+|[:\/\-.\s]+$'), '')
          .trim();
      if (part.isEmpty) continue;
      if (_labelOnlyFragment.hasMatch(part)) continue;
      if (_ocrNoiseCheck.hasMatch(part)) continue;
      kept.add(part);
    }

    if (kept.isNotEmpty) {
      return kept.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    }

    final fallback = trimmed
        .replaceFirst(_leadingLabelStrip, '')
        .replaceFirst(_trailingLabelStrip, '')
        .replaceAll(RegExp(r'^[,;:\-\/\s]+|[,;:\-\/\s]+$'), '')
        .trim();
    return fallback.isNotEmpty ? fallback : trimmed;
  }
}
