import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _img = 'assets/images/banners/slanted_travel_photo.jpg';
const _img2 = 'assets/images/banners/clean_visa_banner.png';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('probe3: 3 banner-like image trees', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(430, 420);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RepaintBoundary(
          key: key,
          child: Column(children: [
            // Case A: kiểu savings (Positioned + ClipRRect + Opacity)
            SizedBox(
              height: 120,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [
                    Color(0xFF0056B3),
                    Color(0xFF1A2238)
                  ]),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(children: [
                    Positioned(
                      right: -10,
                      bottom: -10,
                      top: -10,
                      width: 180,
                      child: ClipRRect(
                        borderRadius:
                            const BorderRadius.horizontal(right: Radius.circular(20)),
                        child: Opacity(
                          opacity: 0.85,
                          child: Image.asset(_img, fit: BoxFit.cover,
                            frameBuilder: (c, child, f, l) => child),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            // Case B: kiểu diagonal (Transform.rotate + Container + ClipRRect + Stack fit expand)
            SizedBox(
              height: 140,
              child: Stack(children: [
                Positioned(
                  right: -10,
                  top: -8,
                  bottom: -12,
                  child: Transform.rotate(
                    angle: -0.18,
                    child: Container(
                      width: 120,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset(_img, fit: BoxFit.cover,
                            frameBuilder: (c, child, f, l) => child),
                        ]),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            // Case C: kiểu home card (Stack + Positioned.fill image + Positioned.fill gradient overlay)
            SizedBox(
              height: 140,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Stack(children: [
                    Positioned.fill(
                      child: Image.asset(_img2, fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                        frameBuilder: (c, child, f, l) => child),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            stops: const [0.0, 0.48, 0.74, 1.0],
                            colors: const [
                              Color(0xFF0F172A),
                              Color(0xF01E293B),
                              Color(0x99334155),
                              Color(0x000F172A),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
    }
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/banner_audit/out/before').createSync(recursive: true);
      File('/tmp/banner_audit/out/before/probe3.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
