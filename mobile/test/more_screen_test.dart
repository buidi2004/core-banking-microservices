import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/presentation/screens/more/more_screen.dart';

void main() {
  group('MoreScreen Minimalist Redesign Tests', () {
    testWidgets('renders minimalist sections and neutral grey icons properly',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: MoreScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Kiểm tra tiêu đề các nhóm mới (SliverList render lười biếng theo viewport)
      expect(find.text('Tiện ích trọng tâm'), findsOneWidget);
      expect(find.text('Tài chính & Nguồn tiền'), findsOneWidget);
      expect(find.text('Tiện ích đời sống'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Cài đặt chung'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Cài đặt chung'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Hỗ trợ & Hợp tác'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Hỗ trợ & Hợp tác'), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 1200));
      await tester.pumpAndSettle();

      // Kiểm tra các nhãn chức năng
      expect(find.text('Quản lý thẻ Sen Hồng (Visa / Napas)'), findsOneWidget);
      expect(find.text('Tiết kiệm Sen Lộc Phát Online'), findsOneWidget);

      // Kiểm tra Icon nét đơn Lucide xám chì (#616161)
      final iconFinder = find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == LucideIcons.creditCard &&
            widget.color == const Color(0xFF616161),
      );
      expect(iconFinder, findsWidgets);

      // Kiểm tra mũi tên điều hướng mảnh (#9E9E9E)
      final chevronFinder = find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == LucideIcons.chevronRight &&
            widget.color == const Color(0xFF9E9E9E),
      );
      expect(chevronFinder, findsWidgets);
    });
  });
}
