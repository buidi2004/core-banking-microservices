import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/utils/chat_icon_mapper.dart';
import 'package:sen_hong_bank/presentation/screens/support/live_chat_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import 'package:sen_hong_bank/presentation/widgets/shader_background.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('LiveChatScreen renders AI chatbot header, welcome message, zero RAG doc leaks, and quick replies',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LiveChatScreen(),
      ),
    );
    await tester.pump();

    // Verify AppBar
    expect(find.text('CSKH Sen Hồng'), findsOneWidget);
    expect(find.text('Trực tuyến 24/7 • Phản hồi tức thì'), findsOneWidget);

    // Verify initial AI assistant greeting
    expect(find.text('Trợ Lý AI Sen Hồng'), findsOneWidget);
    expect(find.textContaining('Trợ lý AI Tài chính Thông minh 24/7'), findsOneWidget);

    // Verify zero RAG source citation chips leak (Clean Banking UX: no .md or internal doc chips)
    expect(find.text('Cẩm nang Sen Hồng'), findsNothing);
    expect(find.textContaining('Tư Vấn Nghiệp Vụ'), findsNothing);

    // Verify quick suggestion chips
    expect(find.text('Biểu phí chuyển tiền Napas 247'), findsOneWidget);
    expect(find.text('Lãi suất tiết kiệm online'), findsOneWidget);
    expect(find.text('Quy định sinh trắc học QĐ 2345'), findsOneWidget);
    expect(find.text('Cách mở thẻ Visa miễn phí'), findsOneWidget);

    // Verify message input field
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Nhập tin nhắn hỗ trợ...'), findsOneWidget);

    // Verify light transparent background matching HomeScreen (no black/dark shader)
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Colors.transparent);
    expect(find.byType(ShaderBackground), findsNothing);
    expect(find.byType(AppBarSeamFade), findsOneWidget);
    expect(find.byType(GlassPage), findsOneWidget);

    // Verify composer uses 100% same Liquid Glass refraction settings as GlassTabBar.bottom
    final composerGlass = tester
        .widgetList<AdaptiveGlass>(find.byType(AdaptiveGlass))
        .where((g) =>
            g.shape is LiquidRoundedRectangle &&
            (g.shape as LiquidRoundedRectangle).borderRadius == 28)
        .toList();
    expect(composerGlass, hasLength(1));
    expect(composerGlass.first.quality, GlassQuality.premium);

    final composerLayer = tester
        .widgetList<AdaptiveLiquidGlassLayer>(
            find.byType(AdaptiveLiquidGlassLayer))
        .firstWhere((l) => l.settings?.bodyMode == GlassBodyMode.clear);
    expect(composerLayer.quality, GlassQuality.premium);
    expect(composerLayer.settings?.frost, 0);
    expect(composerLayer.settings?.frostOpacity, 0);
    expect(composerLayer.settings?.glassColor, const Color(0x4DFBFBFF));

    // Verify AppBar phone & refresh actions are grouped into a single Liquid Glass pill
    final appBarGroup =
        tester.widget<GlassButtonGroup>(find.byType(GlassButtonGroup));
    expect(appBarGroup.items, hasLength(2));
    expect(appBarGroup.borderRadius, 22.0);
    expect(appBarGroup.quality, GlassQuality.premium);
    expect(appBarGroup.settings?.bodyMode, GlassBodyMode.clear);
    expect(appBarGroup.settings?.frost, 0);
    expect(appBarGroup.settings?.frostOpacity, 0);
    expect(appBarGroup.settings?.glassColor, const Color(0x4DFBFBFF));
    expect(find.byIcon(LucideIcons.phoneCall), findsOneWidget);
    expect(find.byIcon(LucideIcons.rotateCcw), findsOneWidget);

    // Verify zero technical leaks of .md extension or internal AI reasoning trace anywhere on screen
    expect(find.textContaining('.md'), findsNothing);
    expect(find.textContaining('Đã suy nghĩ'), findsNothing);
    expect(find.textContaining('TIẾN TRÌNH TƯ DUY'), findsNothing);

    // Verify AI message bubble is aligned flush to the left margin and has uniform 4-corner radius
    final leftAlignedBubbles = tester.widgetList<Align>(find.byType(Align)).where(
          (align) => align.alignment == Alignment.centerLeft,
        );
    expect(leftAlignedBubbles.isNotEmpty, isTrue);

    final agentBubbles = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) {
          final dec = c.decoration;
          return dec is BoxDecoration &&
              dec.color == Colors.white.withValues(alpha: 0.94) &&
              dec.borderRadius == BorderRadius.circular(18);
        });
    expect(agentBubbles, isNotEmpty);

    // Verify avatar only appears in AppBar (1 instance), no repeated avatar next to message bubbles
    expect(find.byType(ChatbotLottieAvatar), findsOneWidget);

    // Verify Assistant Notice banner is visible initially
    expect(
      find.textContaining('Kênh Trợ Lý Tự Động. Kênh kết nối trực tiếp'),
      findsOneWidget,
    );
    final dismissBtn = find.byKey(const Key('dismiss_assistant_notice_button'));
    expect(dismissBtn, findsOneWidget);

    // Tap dismiss button (dấu X) to close the notice banner
    await tester.tap(dismissBtn);
    await tester.pump();

    // Verify notice banner is dismissed and no longer visible
    expect(
      find.textContaining('Kênh Trợ Lý Tự Động. Kênh kết nối trực tiếp'),
      findsNothing,
    );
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

