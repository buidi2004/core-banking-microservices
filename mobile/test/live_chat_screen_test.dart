import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/chat_icon_mapper.dart';
import 'package:sen_hong_bank/presentation/screens/support/live_chat_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/chat_ui_cards.dart';

import 'support/contrast_audit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'LiveChatScreen renders dark crimson AI header, welcome bubble, zero RAG doc leaks, and capsule composer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const LiveChatScreen(),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);

    // Top floating pill header
    expect(find.byIcon(LucideIcons.arrowLeft), findsOneWidget);
    expect(find.byIcon(LucideIcons.ellipsisVertical), findsOneWidget);
    expect(find.text('Trợ Lý AI Sen Hồng'), findsOneWidget);

    // Welcome AI message
    expect(find.textContaining('Trợ lý AI Tài chính Thông minh 24/7'),
        findsOneWidget);

    // Zero RAG source citation chips leak
    expect(find.text('Cẩm nang Sen Hồng'), findsNothing);
    expect(find.textContaining('Tư Vấn Nghiệp Vụ'), findsNothing);
    expect(find.textContaining('.md'), findsNothing);
    expect(find.textContaining('Đã suy nghĩ'), findsNothing);
    expect(find.textContaining('TIẾN TRÌNH TƯ DUY'), findsNothing);

    // Quick suggestion chips
    expect(find.text('Biểu phí chuyển tiền Napas 247'), findsOneWidget);
    expect(find.text('Lãi suất tiết kiệm online'), findsOneWidget);
    expect(find.text('Quy định sinh trắc học QĐ 2345'), findsOneWidget);
    expect(find.text('Cách mở thẻ Visa miễn phí'), findsOneWidget);

    // Capsule composer (không bị nền vuông từ InputDecorationTheme)
    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.decoration?.filled, isFalse);
    expect(textField.decoration?.fillColor, Colors.transparent);
    expect(find.text('Hỏi bất cứ điều gì...'), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrowRight), findsOneWidget);

    // Dark crimson theme background
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFF070709));

    // Contrast check
    final textFindings = collectTextFindings(tester);
    final iconFindings = collectIconFindings(tester);
    expect(countReversed(textFindings), 0);
    expect(countIconReversed(iconFindings), 0);

    // Dismiss Assistant Notice banner
    expect(
      find.textContaining('Kênh Trợ Lý AI Sen Hồng.'),
      findsOneWidget,
    );
    final dismissBtn = find.byKey(const Key('dismiss_assistant_notice_button'));
    expect(dismissBtn, findsOneWidget);
    await tester.tap(dismissBtn);
    await tester.pump();
    expect(
      find.textContaining('Kênh Trợ Lý AI Sen Hồng.'),
      findsNothing,
    );
  });

  testWidgets(
      'LiveChatScreen không bị tràn khung ở 360x780 và 390x844 @1.25x',
      (WidgetTester tester) async {
    final configs = [
      (size: const Size(360, 780), scale: 1.0),
      (size: const Size(390, 844), scale: 1.25),
    ];

    for (final cfg in configs) {
      tester.view.physicalSize = cfg.size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(cfg.scale),
            ),
            child: child!,
          ),
          home: const LiveChatScreen(),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    tester.view.reset();
  });

  testWidgets(
      'ChatUiCardsList darkSurface không tràn khung trong bubble hẹp 250px @1.25x',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.25),
          ),
          child: child!,
        ),
        home: const Scaffold(
          backgroundColor: Color(0xFF070709),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: SizedBox(
              width: 250,
              child: ChatUiCardsList(
                darkSurface: true,
                tokens: SenThemeTokens.classicSapphire,
                cards: [
                  {
                    'type': 'spending_pie_chart',
                    'title': 'Cơ cấu chi tiêu tháng',
                    'fmt_total_spent': '8.450.000 VNĐ',
                    'fmt_monthly_budget': '10.000.000 VNĐ',
                    'monthly_budget_vnd': 10000000,
                    'budget_used_pct': 84.5,
                    'change_pct': 18.0,
                    'categories': [
                      {'name': 'Mua sắm', 'amount': 4000000, 'pct': 47},
                      {'name': 'Ăn uống', 'amount': 2800000, 'pct': 33},
                    ],
                  },
                  {
                    'type': 'loan_schedule_card',
                    'title': 'Lịch trả nợ tham khảo',
                    'first_month_payment': '4.250.000 VNĐ',
                    'total_interest': '5.100.000 VNĐ',
                    'rows': [
                      {'month': 1, 'payment': '4.250.000 VNĐ'},
                    ],
                  },
                  {
                    'type': 'transfer_confirm_card',
                    'fmt_amount': '500.000 VNĐ',
                    'recipient_name': 'BUI VAN DI',
                    'recipient_phone': '0923158725',
                    'fmt_fee': 'Miễn phí',
                    'note': 'Chuyen tien',
                    'is_saved_beneficiary': true,
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ChatIconMapper chuyển emoji trong thẻ phản hồi AI sang icon Lucide chuẩn app',
      (WidgetTester tester) async {
    const sampleResponse = '''
🌟 **TỔNG TÀI SẢN TÍCH LŨY RÒNG:** 100.000.000 VNĐ
💳 1. Tài khoản thanh toán & Ví:
📈 2. Sổ tiết kiệm sinh lời:
💼 4. Dư nợ vay tiêu dùng:
🛡️ 5. An toàn & Bảo mật:
👉 Quý khách có thể bấm chọn nhanh các gợi ý bên dưới!
✅ Đã kích hoạt • ⚠️ Lưu ý • ❌ Bị chặn
''';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              final spans = <InlineSpan>[];
              for (final match
                  in ChatIconMapper.emojiPattern.allMatches(sampleResponse)) {
                spans.add(WidgetSpan(
                  child: ChatIconMapper.buildInlineBadge(match.group(0)!),
                ));
              }
              return Text.rich(TextSpan(children: spans));
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(LucideIcons.sparkles), findsOneWidget);
    expect(find.byIcon(LucideIcons.creditCard), findsOneWidget);
    expect(find.byIcon(LucideIcons.trendingUp), findsOneWidget);
    expect(find.byIcon(LucideIcons.briefcase), findsOneWidget);
    expect(find.byIcon(LucideIcons.shieldCheck), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrowRight), findsOneWidget);
    expect(find.byIcon(LucideIcons.checkCircle2), findsOneWidget);
    expect(find.byIcon(LucideIcons.alertTriangle), findsOneWidget);
    expect(find.byIcon(LucideIcons.xCircle), findsOneWidget);
  });
}
