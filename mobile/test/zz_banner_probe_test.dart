import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('probe: render asset images directly', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(390, 400);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RepaintBoundary(
          key: key,
          child: Column(children: [
            SizedBox(
              height: 120,
              child: Image.asset('assets/images/banners/clean_visa_banner.png',
                  fit: BoxFit.cover),
            ),
            SizedBox(
              height: 120,
              child: Image.asset('assets/images/banners/slanted_travel_photo.jpg',
                  fit: BoxFit.cover),
            ),
            const SizedBox(
              height: 120,
              child: ColoredBox(color: Colors.blue),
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
      Directory('/tmp/banner_audit/out/before')
          .createSync(recursive: true);
      File('/tmp/banner_audit/out/before/probe_assets.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
