import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/utils/display_name_sanitizer.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';

void main() {
  group('DisplayNameSanitizer.clean', () {
    test('loại bỏ nhãn OCR song ngữ bị dính từ CCCD cũ', () {
      expect(
        DisplayNameSanitizer.clean('Full nane, BÙI VÀNDĨ, Ngly sinhi Dat...'),
        'BÙI VÀNDĨ',
      );
      expect(
        DisplayNameSanitizer.clean(
          'Họ và tên / Full name: BÙI VĂN DĨ, Ngày sinh / Date of birth: 15/08/1998',
        ),
        'BÙI VĂN DĨ',
      );
      expect(
        DisplayNameSanitizer.clean('Full nane, NGUYEN VAN DAT, Ngly sinhi Dat...'),
        'NGUYEN VAN DAT',
      );
    });

    test('giữ nguyên tên tiếng Việt hợp lệ và xử lý null/rỗng', () {
      expect(DisplayNameSanitizer.clean('BÙI VĂN DĨ'), 'BÙI VĂN DĨ');
      expect(DisplayNameSanitizer.clean('  Nguyễn   Văn   An  '), 'Nguyễn Văn An');
      expect(DisplayNameSanitizer.clean(null), '');
      expect(DisplayNameSanitizer.clean('   '), '');
    });
  });

  testWidgets('VietnamHeroHeader hiển thị tên đã làm sạch thay vì nhãn OCR',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VietnamHeroHeader(
              balance: 100000000,
              isHidden: false,
              unreadCount: 0,
              displayName: 'Full nane, BÙI VÀNDĨ, Ngly sinhi Dat...',
              accountNumber: '0987654321',
              onToggleVisibility: () {},
              onNotificationTap: () {},
              onSearchTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('BÙI VÀNDĨ'), findsOneWidget);
    expect(find.textContaining('Full nane'), findsNothing);
    expect(find.textContaining('Ngly sinhi'), findsNothing);
  });
}
