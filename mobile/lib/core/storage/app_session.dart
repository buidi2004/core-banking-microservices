/// Trạng thái phiên làm việc trong RAM (không lưu đĩa).
/// Mỗi lần mở app từ đầu (cold start) `unlocked = false`, buộc người dùng
/// xác thực bằng FaceID / mật khẩu trước khi vào Trang chủ.
class AppSession {
  AppSession._();

  static bool _unlocked = false;

  static bool get unlocked => _unlocked;

  static set unlocked(bool value) {
    _unlocked = value;
    if (!value) {
      homePromoPopupShown = false;
    }
  }

  /// Đảm bảo popup quảng bá tại Trang chủ chỉ tự bật một lần mỗi phiên đăng nhập.
  static bool homePromoPopupShown = false;
}
