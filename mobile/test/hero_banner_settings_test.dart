import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/theme/hero_banner_notifier.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/crimson_aura_background.dart';
import 'package:sen_hong_bank/presentation/widgets/hero_banner_settings_card.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ảnh PNG 1x1 hợp lệ dùng để kiểm thử luồng tải ảnh từ thiết bị.
final Uint8List _validTestPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await HeroBannerNotifier.init();
  });

  test(
      'HeroBannerNotifier cung cấp đúng 13 mẫu Hero và toàn bộ asset đều nạp được',
      () async {
    expect(HeroBannerNotifier.presets, hasLength(13));
    final ids = HeroBannerNotifier.presets.map((e) => e.id).toSet();
    final paths = HeroBannerNotifier.presets.map((e) => e.assetPath).toSet();
    expect(ids, hasLength(13));
    expect(paths, hasLength(13));

    for (final preset in HeroBannerNotifier.presets) {
      if (preset.assetPath == CrimsonAuraBackground.sourceKey) {
        continue;
      }
      final data = await rootBundle.load(preset.assetPath);
      expect(data.lengthInBytes, greaterThan(0),
          reason: 'Asset thiếu hoặc rỗng: ${preset.assetPath}');
    }
  });

  testWidgets(
      'SettingsScreen hiển thị 13 mẫu Hero, chọn mẫu cập nhật ngay cho VietnamHeroHeader và lưu bền vững',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: DefaultTabController(
          length: 2,
          child: Scaffold(
            body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                const SettingsScreen(),
                SingleChildScrollView(
                  child: VietnamHeroHeader(
                    balance: 12580000,
                    isHidden: false,
                    displayName: 'BUI GIA BAO',
                    accountNumber: '0987654321',
                    onToggleVisibility: () {},
                  ),
                ),
              ],
            ),
            bottomNavigationBar: const TabBar(
              tabs: [
                Tab(text: 'Cài đặt'),
                Tab(text: 'Trang chủ'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab1 = find.byKey(const ValueKey('appearance_studio_tab_1'));
    await tester.scrollUntilVisible(
      studioTab1,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab1);
    await tester.pumpAndSettle();

    expect(find.text('Hero Trang chủ'), findsOneWidget);
    expect(find.text('13 MẪU HERO SENBANK & VIỆT NAM'), findsOneWidget);

    // Thu hẹp trong HeroBannerSettingsCard vì thẻ Hình nền Đăng nhập cũng dùng chung tên mẫu
    final heroCardPresetFinder = find.descendant(
      of: find.byType(HeroBannerSettingsCard),
      matching: find.text('Ruộng bậc thang Sa Pa'),
    );
    await tester.scrollUntilVisible(
      heroCardPresetFinder,
      200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    for (final preset in HeroBannerNotifier.presets) {
      expect(
        find.descendant(
          of: find.byType(HeroBannerSettingsCard),
          matching: find.text(preset.title),
        ),
        findsOneWidget,
      );
    }

    // Chọn mẫu "Vịnh Hạ Long"
    final halongFinder = find.descendant(
      of: find.byType(HeroBannerSettingsCard),
      matching: find.text('Vịnh Hạ Long'),
    );
    await tester.scrollUntilVisible(
      halongFinder,
      -200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(halongFinder);
    await tester.pumpAndSettle();

    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      'assets/images/banners/halong_bay.webp',
    );
    await tester.scrollUntilVisible(
      find.text('Đang áp dụng: Vịnh Hạ Long'),
      -200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Đang áp dụng: Vịnh Hạ Long'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Mặc định'), findsOneWidget);

    // Chuyển sang tab Trang chủ và xác nhận VietnamHeroHeader hiển thị đúng ảnh Vịnh Hạ Long
    await tester.tap(find.text('Trang chủ'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assets/images/banners/halong_bay.webp')),
      findsWidgets,
    );

    // Quay lại tab Cài đặt và mở lại tab Hero Trang chủ để khôi phục mặc định
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      studioTab1,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab1);
    await tester.pumpAndSettle();

    // Xác nhận SharedPreferences lưu lại lựa chọn khi khởi tạo lại app
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(AppConstants.keyHeroBanner),
      'assets/images/banners/halong_bay.webp',
    );
    await HeroBannerNotifier.init();
    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      'assets/images/banners/halong_bay.webp',
    );

    // Nhấn nút khôi phục mặc định
    final resetHeroBtn = find.widgetWithText(TextButton, 'Mặc định');
    await tester.scrollUntilVisible(
      resetHeroBtn,
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(resetHeroBtn);
    await tester.pumpAndSettle();
    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      HeroBannerNotifier.defaultAssetPath,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Tải ảnh Hero từ thiết bị (Thư viện) cập nhật live lên VietnamHeroHeader, chuyển qua mẫu và xóa ảnh tùy chỉnh',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    ImageSource? requestedSource;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          heroImagePicker: (source) async {
            requestedSource = source;
            return _validTestPngBytes;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab1 = find.byKey(const ValueKey('appearance_studio_tab_1'));
    await tester.scrollUntilVisible(
      studioTab1,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab1);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Tải từ thiết bị'),
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tải từ thiết bị'));
    await tester.pumpAndSettle();

    expect(requestedSource, ImageSource.gallery);
    expect(HeroBannerNotifier.bannerNotifier.value.isCustom, isTrue);
    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      startsWith('data:image/png;base64,'),
    );
    expect(find.text('Ảnh đã tải lên từ thiết bị'), findsOneWidget);
    expect(find.text('Đang sử dụng làm Hero Trang chủ'), findsOneWidget);

    // Đổi sang một mẫu có sẵn rồi quay lại ảnh tùy chỉnh đã lưu
    final goldenBridgeFinder = find.descendant(
      of: find.byType(HeroBannerSettingsCard),
      matching: find.text('Cầu Vàng Bà Nà'),
    );
    await tester.scrollUntilVisible(
      goldenBridgeFinder,
      200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(goldenBridgeFinder);
    await tester.pumpAndSettle();
    expect(HeroBannerNotifier.bannerNotifier.value.isCustom, isFalse);

    await tester.scrollUntilVisible(
      find.text('Ảnh đã tải lên từ thiết bị'),
      -200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Chạm để áp dụng lại ảnh này'), findsOneWidget);

    await tester.tap(find.text('Ảnh đã tải lên từ thiết bị'));
    await tester.pumpAndSettle();
    expect(HeroBannerNotifier.bannerNotifier.value.isCustom, isTrue);

    // Xóa ảnh tùy chỉnh -> quay về mặc định
    await tester.tap(find.byIcon(CupertinoIcons.trash));
    await tester.pumpAndSettle();
    expect(HeroBannerNotifier.bannerNotifier.value.hasCustomSaved, isFalse);
    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      HeroBannerNotifier.defaultAssetPath,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chặn ảnh vượt quá 5 MB khi tải từ thiết bị', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final oversized = Uint8List(5 * 1024 * 1024 + 1);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          heroImagePicker: (_) async => oversized,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).last;
    final studioTab1 = find.byKey(const ValueKey('appearance_studio_tab_1'));
    await tester.scrollUntilVisible(
      studioTab1,
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(studioTab1);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Chụp ảnh mới'),
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chụp ảnh mới'));
    await tester.pumpAndSettle();

    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      HeroBannerNotifier.defaultAssetPath,
    );
    expect(
      find.text(
          'Ảnh vượt quá dung lượng tối đa 5 MB. Vui lòng chọn ảnh nhẹ hơn.'),
      findsOneWidget,
    );
  });
}
