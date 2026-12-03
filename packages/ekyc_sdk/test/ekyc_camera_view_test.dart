import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:ekyc_sdk/src/ui/ekyc_camera_view.dart';
import 'package:ekyc_sdk/src/liveness/active_liveness_detector.dart';

void main() {
  group('BiometricOvalCutoutPainter Tests', () {
    test('BiometricOvalCutoutPainter paints even-odd path without throwing',
        () {
      const painter = BiometricOvalCutoutPainter(
        ovalRect: Rect.fromLTWH(50, 100, 200, 300),
        overlayColor: Color(0xB3000000),
        borderColor: Color(0xFF00E5FF),
        borderWidth: 2.5,
      );

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(300, 600);

      // Verify painting runs smoothly with zero errors
      expect(() => painter.paint(canvas, size), returnsNormally);

      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test(
        'BiometricOvalCutoutPainter shouldRepaint responds correctly to property changes',
        () {
      const painterA = BiometricOvalCutoutPainter(
        ovalRect: Rect.fromLTWH(50, 100, 200, 300),
      );
      const painterB = BiometricOvalCutoutPainter(
        ovalRect: Rect.fromLTWH(50, 100, 200, 300),
      );
      const painterC = BiometricOvalCutoutPainter(
        ovalRect: Rect.fromLTWH(60, 100, 200, 300),
      );

      expect(painterA.shouldRepaint(painterB), isFalse);
      expect(painterA.shouldRepaint(painterC), isTrue);
    });
  });

  group('FaceIdCircleRingPainter Tests', () {
    test(
        'paints circular cutout and radial ticks across all states without throwing',
        () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(390, 844);

      for (final state in FaceIdRingVisualState.values) {
        final painter = FaceIdCircleRingPainter(
          center: const Offset(195, 354),
          radius: 132,
          progress: state == FaceIdRingVisualState.completed ? 1.0 : 0.45,
          sweepPhase: 0.35,
          pulsePhase: 0.5,
          rippleProgress: 0.4,
          state: state,
          drawCutout: true,
        );
        expect(() => painter.paint(canvas, size), returnsNormally);
      }

      final reducedPainter = FaceIdCircleRingPainter(
        center: const Offset(195, 354),
        radius: 132,
        progress: 0.5,
        state: FaceIdRingVisualState.aligned,
        drawCutout: false,
        reducedMotion: true,
      );
      expect(() => reducedPainter.paint(canvas, size), returnsNormally);

      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('shouldRepaint responds to visual property changes', () {
      const base = FaceIdCircleRingPainter(
        center: Offset(180, 300),
        radius: 120,
        progress: 0.25,
        sweepPhase: 0.1,
        state: FaceIdRingVisualState.aligned,
      );
      const identical = FaceIdCircleRingPainter(
        center: Offset(180, 300),
        radius: 120,
        progress: 0.25,
        sweepPhase: 0.1,
        state: FaceIdRingVisualState.aligned,
      );
      const moved = FaceIdCircleRingPainter(
        center: Offset(180, 310),
        radius: 120,
        progress: 0.25,
        sweepPhase: 0.1,
        state: FaceIdRingVisualState.aligned,
      );
      const progressed = FaceIdCircleRingPainter(
        center: Offset(180, 300),
        radius: 120,
        progress: 0.66,
        sweepPhase: 0.1,
        state: FaceIdRingVisualState.aligned,
      );

      expect(base.shouldRepaint(identical), isFalse);
      expect(base.shouldRepaint(moved), isTrue);
      expect(base.shouldRepaint(progressed), isTrue);
    });
  });

  group('ActiveLivenessDetector Face Inside Oval Geometry Tests', () {
    test('Face centered within tolerance is recognized inside oval', () {
      final detector = ActiveLivenessDetector();

      // Giả lập khuôn mặt nằm chính giữa màn hình (width: 480, height: 640)
      // Trung tâm: (240, 320)
      const face = EkycFaceObservation(
        boundingBox: Rect.fromLTWH(140, 200, 200,
            240), // Center: (240, 320), width: 200 (41.6% of 480)
      );

      final isInside = detector.isFaceInsideOval(
        face: face,
        previewWidth: 480,
        previewHeight: 640,
      );

      expect(isInside, isTrue);
    });

    test('Face shifted beyond 22% tolerance is rejected', () {
      final detector = ActiveLivenessDetector();

      // Khuôn mặt bị lệch sang góc trái quá mức
      const face = EkycFaceObservation(
        boundingBox: Rect.fromLTWH(10, 200, 200,
            240), // Center: (110, 320) -> diffX = 130 > 480 * 0.22 = 105.6
      );

      final isInside = detector.isFaceInsideOval(
        face: face,
        previewWidth: 480,
        previewHeight: 640,
      );

      expect(isInside, isFalse);
    });
  });
}
