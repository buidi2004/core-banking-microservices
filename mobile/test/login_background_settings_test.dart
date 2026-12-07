import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/login_background_settings_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ảnh PNG 1x1 hợp lệ dùng để kiểm thử luồng tải ảnh từ thiết bị.
final Uint8List _validTestPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Tìm lớp phủ navy của hình nền Đăng nhập.
final Finder _veilFinder = find.byKey(LoginBackgroundNotifier.scrimKey);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LoginBackgroundNotifier.init();
  });

  test(
      'LoginBackgroundNotifier cung cấp đúng 12 mẫu nền và toàn bộ asset đều nạp được',
      () async {
    expect(LoginBackgroundNotifier.presets, hasLength(12));
    final ids = LoginBackgroundNotifier.presets.map((e) => e.id).toSet();
    final paths =
        LoginBackgroundNotifier.presets.map((e) => e.assetPath).toSet();
    expect(ids, hasLength(12));
    expect(paths, hasLength(12));

    for (final preset in LoginBackgroundNotifier.presets) {
      final data = await rootBundle.load(preset.assetPath);
      expect(data.lengthInBytes, greaterThan(0),
          reason: 'Asset thiếu hoặc rỗng: ${preset.assetPath}');
    }
  });

  testWidgets(
      'SettingsScreen hiển thị 6 mẫu nền Đăng nhập, chọn mẫu cập nhật ngay notifier và lưu bền vững',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab2 = find.byKey(const ValueKey('appearance_studio_tab_2'));
    await tester.scrollUntilVisible(
      studioTab2,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab2);
    await tester.pumpAndSettle();

    expect(find.text('Nền Đăng nhập'), findsOneWidget);
    expect(find.text('12 MẪU NỀN ĐĂNG NHẬP SENBANK'), findsOneWidget);
    expect(find.text('Nền đang áp dụng: Biển Nhiệt Đới'), findsOneWidget);

    // Chọn mẫu "Non nước Tràng An" trong thẻ Hình nền Đăng nhập
    // (tìm thu hẹp trong LoginBackgroundSettingsCard vì Hero Banner cũng có mẫu trùng tên)
    final cardPresetFinder = find.descendant(
      of: find.byType(LoginBackgroundSettingsCard),
      matching: find.text('Non nước Tràng An'),
    );
    await tester.scrollUntilVisible(
      cardPresetFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(cardPresetFinder, findsOneWidget);

    await tester.tap(cardPresetFinder);
    await tester.pumpAndSettle();

    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      'assets/images/banners/trang_an.webp',
    );
    expect(find.text('Nền đang áp dụng: Non nước Tràng An'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Nền mặc định'), findsOneWidget);

    // Xác nhận SharedPreferences lưu lại lựa chọn khi khởi tạo lại notifier
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(AppConstants.keyLoginBackground),
      'assets/images/banners/trang_an.webp',
    );
    await LoginBackgroundNotifier.init();
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      'assets/images/banners/trang_an.webp',
    );

    // Nhấn nút khôi phục nền mặc định
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, 'Nền mặc định'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Nền mặc định'));
    await tester.pumpAndSettle();
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      LoginBackgroundNotifier.defaultAssetPath,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Tải ảnh nền từ thiết bị (Thư viện) cập nhật notifier, chuyển qua mẫu và xóa ảnh tùy chỉnh',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    ImageSource? requestedSource;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          loginBgImagePicker: (source) async {
            requestedSource = source;
            return _validTestPngBytes;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab2 = find.byKey(const ValueKey('appearance_studio_tab_2'));
    await tester.scrollUntilVisible(
      studioTab2,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab2);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Tải ảnh nền'),
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tải ảnh nền'));
    await tester.pumpAndSettle();

    expect(requestedSource, ImageSource.gallery);
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isTrue);
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      startsWith('data:image/png;base64,'),
    );
    expect(find.text('Ảnh nền đã tải lên'), findsOneWidget);
    expect(find.text('Đang dùng làm nền Màn Đăng nhập'), findsOneWidget);

    // Đổi sang một mẫu có sẵn rồi quay lại ảnh tùy chỉnh đã lưu
    final glassPresetFinder = find.descendant(
      of: find.byType(LoginBackgroundSettingsCard),
      matching: find.text('Kính Liquid Glass'),
    );
    await tester.scrollUntilVisible(
      glassPresetFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(glassPresetFinder);
    await tester.pumpAndSettle();
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isFalse);

    await tester.scrollUntilVisible(
      find.text('Ảnh nền đã tải lên'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Chạm để áp dụng lại ảnh này'), findsOneWidget);

    await tester.tap(find.text('Ảnh nền đã tải lên'));
    await tester.pumpAndSettle();
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isTrue);

    // Xóa ảnh tùy chỉnh -> quay về nền kính mặc định
    await tester.tap(find.byIcon(CupertinoIcons.delete));
    await tester.pumpAndSettle();
    expect(LoginBackgroundNotifier.backgroundNotifier.value.hasCustomSaved,
        isFalse);
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      LoginBackgroundNotifier.defaultAssetPath,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chặn ảnh nền vượt quá 5 MB khi tải từ thiết bị', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final oversized = Uint8List(5 * 1024 * 1024 + 1);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          loginBgImagePicker: (_) async => oversized,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab2 = find.byKey(const ValueKey('appearance_studio_tab_2'));
    await tester.scrollUntilVisible(
      studioTab2,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab2);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Chụp ảnh nền'),
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chụp ảnh nền'));
    await tester.pumpAndSettle();

    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      LoginBackgroundNotifier.defaultAssetPath,
    );
    expect(
      find.text(
          'Ảnh vượt quá dung lượng tối đa 5 MB. Vui lòng chọn ảnh nhẹ hơn.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'LoginScreen vẽ hình nền tùy chỉnh đã chọn và bỏ vẽ lớp đè khi nền mặc định',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Nền mặc định: hiển thị đúng ảnh Biển Nhiệt Đới mặc định, chưa vẽ Vịnh Hạ Long
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump();
    expect(
      find.byKey(const ValueKey(LoginBackgroundNotifier.defaultAssetPath)),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('assets/images/banners/halong_bay.webp')),
      findsNothing,
    );

    // Chọn mẫu Vịnh Hạ Long -> LoginScreen vẽ đúng ảnh mẫu
    await LoginBackgroundNotifier.selectPreset(
      LoginBackgroundNotifier.presets.firstWhere((p) => p.id == 'halong_bay'),
    );
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assets/images/banners/halong_bay.webp')),
      findsOneWidget,
    );
    // Lớp phủ navy bảo đảm chữ màu tối đọc được trên ảnh nền
    expect(_veilFinder, findsOneWidget);

    // Ảnh tùy chỉnh từ thiết bị -> Image.memory với khóa mem_*
    await LoginBackgroundNotifier.setCustomImageBytes(_validTestPngBytes);
    await tester.pumpAndSettle();
    final memImageFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>).value.startsWith('mem_'),
    );
    expect(memImageFinder, findsOneWidget);

    // Khôi phục mặc định -> bỏ vẽ lớp đè để nền kính toàn app hiển thị xuyên qua
    await LoginBackgroundNotifier.resetToDefault();
    await tester.pumpAndSettle();
    expect(memImageFinder, findsNothing);
    expect(_veilFinder, findsOneWidget); // nền mặc định vẫn có lớp phủ
    expect(tester.takeException(), isNull);
  });
}
