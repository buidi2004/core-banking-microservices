import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/theme/custom_media_image_helper.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/crimson_aura_background.dart';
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
      'LoginBackgroundNotifier cung cấp đúng 13 mẫu nền và toàn bộ asset đều nạp được',
      () async {
    expect(LoginBackgroundNotifier.presets, hasLength(13));
    final ids = LoginBackgroundNotifier.presets.map((e) => e.id).toSet();
    final paths =
        LoginBackgroundNotifier.presets.map((e) => e.assetPath).toSet();
    expect(ids, hasLength(13));
    expect(paths, hasLength(13));

    for (final preset in LoginBackgroundNotifier.presets) {
      if (preset.assetPath == CrimsonAuraBackground.sourceKey) {
        continue;
      }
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
    expect(find.text('13 MẪU NỀN ĐĂNG NHẬP SENBANK'), findsOneWidget);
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

  testWidgets(
      'Tải ảnh trực tiếp trên LoginScreen (Thư viện / Chụp ảnh), xóa ảnh & từ chối tệp hỏng không Crash',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Uint8List? nextPick = _validTestPngBytes;
    PlatformException? nextException;
    ImageSource? lastSource;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          imagePickerOverride: (source) async {
            lastSource = source;
            final ex = nextException;
            if (ex != null) throw ex;
            return nextPick;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Mở sheet đổi hình nền ngay trên LoginScreen
    await tester.tap(find.text('Thay ảnh nền'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('login_sheet_gallery_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('login_sheet_camera_btn')), findsOneWidget);

    // 1. Tải ảnh PNG hợp lệ từ thư viện -> cập nhật nền LoginScreen ngay lập tức
    await tester.tap(find.byKey(const ValueKey('login_sheet_gallery_btn')));
    await tester.pumpAndSettle();

    expect(lastSource, ImageSource.gallery);
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isTrue);
    expect(find.text('Đã cập nhật hình nền Màn Đăng nhập!'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('login_sheet_saved_custom_tile')), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    // Không lưu trùng Base64 gấp đôi: key chính dùng sentinel, Base64 chỉ lưu 1 bản
    expect(
      prefs.getString(AppConstants.keyLoginBackground),
      CustomMediaImageHelper.customSentinel,
    );
    expect(
      prefs.getString(AppConstants.keyCustomLoginBackground),
      startsWith('data:image/png;base64,'),
    );

    // Đóng sheet để kiểm tra Image.memory đang render trên LoginScreen
    await tester.tapAt(const Offset(210, 40));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('mem_'),
      ),
      findsOneWidget,
    );

    // Re-init từ SharedPreferences vẫn khôi phục đúng ảnh custom từ sentinel
    LoginBackgroundNotifier.backgroundNotifier.value =
        const LoginBackgroundState(source: LoginBackgroundNotifier.defaultAssetPath);
    await LoginBackgroundNotifier.init();
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isTrue);

    // 2. Mở lại sheet và thử tải tệp hỏng -> báo lỗi rõ, không ghi đè nền hiện tại
    await tester.tap(find.text('Thay ảnh nền'));
    await tester.pumpAndSettle();
    nextPick = Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6]);
    await tester.tap(find.byKey(const ValueKey('login_sheet_camera_btn')));
    await tester.pumpAndSettle();
    expect(lastSource, ImageSource.camera);
    expect(
      find.text(
          'Tệp ảnh không hợp lệ hoặc bị hỏng. Vui lòng chọn ảnh PNG, JPG hoặc WEBP.'),
      findsOneWidget,
    );
    expect(LoginBackgroundNotifier.backgroundNotifier.value.isCustom, isTrue);

    // 3. Từ chối quyền truy cập ảnh -> thông báo thân thiện, không văng exception
    nextException = PlatformException(
      code: 'photo_access_denied',
      message: 'User denied permission',
    );
    await tester.tap(find.byKey(const ValueKey('login_sheet_gallery_btn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không thể truy cập ảnh'), findsOneWidget);
    nextException = null;

    // 4. Xóa ảnh tùy chỉnh ngay trên sheet LoginScreen -> về nền mặc định
    await tester.tap(find.byKey(const ValueKey('login_sheet_clear_custom_btn')));
    await tester.pumpAndSettle();
    expect(LoginBackgroundNotifier.backgroundNotifier.value.hasCustomSaved,
        isFalse);
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      LoginBackgroundNotifier.defaultAssetPath,
    );
    expect(tester.takeException(), isNull);
  });

  test('LoginBackgroundNotifier fallback an toàn khi sentinel custom bị hỏng',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.keyLoginBackground: CustomMediaImageHelper.customSentinel,
      AppConstants.keyCustomLoginBackground: '',
    });
    await LoginBackgroundNotifier.init();
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      LoginBackgroundNotifier.defaultAssetPath,
    );
    expect(LoginBackgroundNotifier.backgroundNotifier.value.hasCustomSaved,
        isFalse);
  });
}
