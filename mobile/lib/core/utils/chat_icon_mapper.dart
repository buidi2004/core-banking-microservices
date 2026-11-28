import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';

/// Đặc tả biểu tượng ứng dụng chuẩn Lucide thay thế emoji thô trong thẻ phản hồi AI.
class ChatEmojiIconSpec {
  final IconData icon;
  final Color color;
  final Color background;

  const ChatEmojiIconSpec({
    required this.icon,
    required this.color,
    required this.background,
  });
}

/// Ánh xạ thống nhất toàn bộ emoji từ Chatbot backend sang bộ icon Lucide chuẩn của Sen Hồng Bank.
class ChatIconMapper {
  ChatIconMapper._();

  static final RegExp emojiPattern = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2300}-\u{23FF}][\u{FE0E}\u{FE0F}]?',
    unicode: true,
  );

  static const ChatEmojiIconSpec _brandDefault = ChatEmojiIconSpec(
    icon: LucideIcons.sparkles,
    color: AppColors.primaryText,
    background: AppColors.infoBg,
  );

  static const ChatEmojiIconSpec _successSpec = ChatEmojiIconSpec(
    icon: LucideIcons.checkCircle2,
    color: AppColors.successTextLight,
    background: AppColors.successBg,
  );

  static const ChatEmojiIconSpec _warningSpec = ChatEmojiIconSpec(
    icon: LucideIcons.alertTriangle,
    color: AppColors.warningText,
    background: AppColors.warningBg,
  );

  static const ChatEmojiIconSpec _errorSpec = ChatEmojiIconSpec(
    icon: LucideIcons.xCircle,
    color: AppColors.errorText,
    background: AppColors.errorBg,
  );

  static ChatEmojiIconSpec _brand(IconData icon) => ChatEmojiIconSpec(
        icon: icon,
        color: AppColors.primaryText,
        background: AppColors.infoBg,
      );

  static final Map<String, ChatEmojiIconSpec> _table = {
    // Tổng quan, nổi bật & điều hướng
    '🌟': _brand(LucideIcons.sparkles),
    '👉': _brand(LucideIcons.arrowRight),
    '🎯': _brand(LucideIcons.target),
    '🚀': _brand(LucideIcons.rocket),
    '💡': _brand(LucideIcons.lightbulb),
    '📌': _brand(LucideIcons.pin),
    '📍': _brand(LucideIcons.mapPin),
    '🔍': _brand(LucideIcons.search),

    // Tài khoản, ví, thẻ & tiền tệ
    '💳': _brand(LucideIcons.creditCard),
    '💰': _brand(LucideIcons.wallet),
    '💵': _brand(LucideIcons.banknote),
    '💎': _brand(LucideIcons.gem),
    '👑': _brand(LucideIcons.crown),
    '🥇': _brand(LucideIcons.award),
    '🎁': _brand(LucideIcons.gift),
    '🏷': _brand(LucideIcons.tag),
    '🧾': _brand(LucideIcons.receipt),
    '🧮': _brand(LucideIcons.calculator),

    // Biểu đồ, tiết kiệm & vay
    '📈': _brand(LucideIcons.trendingUp),
    '📉': _brand(LucideIcons.trendingDown),
    '📊': _brand(LucideIcons.barChart3),
    '💼': _brand(LucideIcons.briefcase),
    '🏦': _brand(LucideIcons.landmark),
    '🏧': _brand(LucideIcons.creditCard),
    '⚖': _brand(LucideIcons.scale),

    // Bảo mật, eKYC & xác thực
    '🛡': _brand(LucideIcons.shieldCheck),
    '🔒': _brand(LucideIcons.lock),
    '🔐': _brand(LucideIcons.lock),
    '🔑': _brand(LucideIcons.keyRound),
    '🪪': _brand(LucideIcons.idCard),

    // Trạng thái & cảnh báo
    '✅': _successSpec,
    '🟢': const ChatEmojiIconSpec(
      icon: LucideIcons.circleDot,
      color: AppColors.successTextLight,
      background: AppColors.successBg,
    ),
    '⚠': _warningSpec,
    '🚨': const ChatEmojiIconSpec(
      icon: LucideIcons.siren,
      color: AppColors.warningText,
      background: AppColors.warningBg,
    ),
    '❌': _errorSpec,
    '🛑': const ChatEmojiIconSpec(
      icon: LucideIcons.octagonAlert,
      color: AppColors.errorText,
      background: AppColors.errorBg,
    ),
    '🔴': const ChatEmojiIconSpec(
      icon: LucideIcons.circleDot,
      color: AppColors.errorText,
      background: AppColors.errorBg,
    ),

    // Thời gian & lịch
    '⏰': _brand(LucideIcons.clock),
    '⏱': _brand(LucideIcons.clock),
    '⏳': _brand(LucideIcons.hourglass),
    '🕒': _brand(LucideIcons.clock),
    '📅': _brand(LucideIcons.calendar),
    '🗓': _brand(LucideIcons.calendar),

    // Tài liệu, thông báo & thiết bị
    '📋': _brand(LucideIcons.clipboardList),
    '📑': _brand(LucideIcons.fileText),
    '📚': _brand(LucideIcons.bookOpen),
    '📝': _brand(LucideIcons.fileEdit),
    '📧': _brand(LucideIcons.mail),
    '📱': _brand(LucideIcons.smartphone),
    '📲': _brand(LucideIcons.smartphone),
    '🔔': _brand(LucideIcons.bell),
    '🔄': _brand(LucideIcons.refreshCw),
    '🔌': _brand(LucideIcons.plug),
    '🖨': _brand(LucideIcons.printer),
    '⚡': _brand(LucideIcons.zap),
    '🧠': _brand(LucideIcons.brain),
    '🧪': _brand(LucideIcons.flaskConical),

    // Đời sống, địa điểm & cá nhân
    '✈': _brand(LucideIcons.plane),
    '🚗': _brand(LucideIcons.car),
    '🌍': _brand(LucideIcons.globe),
    '🌐': _brand(LucideIcons.globe),
    '🏛': _brand(LucideIcons.landmark),
    '🏠': _brand(LucideIcons.home),
    '🏢': _brand(LucideIcons.building2),
    '🏥': _brand(LucideIcons.hospital),
    '🏪': _brand(LucideIcons.store),
    '🎓': _brand(LucideIcons.graduationCap),
    '☕': _brand(LucideIcons.coffee),
    '🍲': _brand(LucideIcons.utensils),
    '🏺': _brand(LucideIcons.award),
    '👤': _brand(LucideIcons.user),
    '👨': _brand(LucideIcons.user),
    '👩': _brand(LucideIcons.user),
    '👧': _brand(LucideIcons.user),
    '👶': _brand(LucideIcons.user),
    '👮': _brand(LucideIcons.shieldCheck),
  };

  /// Tra cứu icon Lucide ứng với emoji thô (bỏ qua variation selector FE0E/FE0F).
  static ChatEmojiIconSpec resolve(String rawEmoji) {
    final normalized = rawEmoji.replaceAll(RegExp(r'[\uFE0E\uFE0F]'), '');
    return _table[normalized] ?? _brandDefault;
  }

  /// Tạo widget icon badge chuẩn giao diện Sen Hồng Bank thay cho emoji trong chat card.
  static Widget buildInlineBadge(String rawEmoji) {
    final spec = resolve(rawEmoji);
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: spec.background,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: spec.color.withValues(alpha: 0.16),
            width: 0.6,
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          spec.icon,
          size: 12.5,
          color: spec.color,
        ),
      ),
    );
  }
}
