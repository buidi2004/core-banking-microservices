import 'dart:math';
import 'dart:ui' show Rect;
import '../models/ekyc_models.dart';

/// Pure-Dart representation of detected face metrics for [ActiveLivenessDetector].
class EkycFaceObservation {
  final Rect boundingBox;
  final double? leftEyeOpenProbability;
  final double? rightEyeOpenProbability;
  final double? headEulerAngleY;
  final double? smilingProbability;

  const EkycFaceObservation({
    required this.boundingBox,
    this.leftEyeOpenProbability,
    this.rightEyeOpenProbability,
    this.headEulerAngleY,
    this.smilingProbability,
  });
}

class ActiveLivenessDetector {
  final List<LivenessChallenge> challenges;
  int _currentStepIndex = 0;
  bool _isCompleted = false;

  ActiveLivenessDetector({List<LivenessChallenge>? customChallenges})
      : challenges = (customChallenges != null && customChallenges.isNotEmpty)
            ? List.unmodifiable(customChallenges)
            : _generateRandomChallenges();

  static List<LivenessChallenge> _generateRandomChallenges() {
    final list = [
      LivenessChallenge.blink,
      Random().nextBool()
          ? LivenessChallenge.turnLeft
          : LivenessChallenge.turnRight,
      LivenessChallenge.smile,
    ];
    return list;
  }

  LivenessChallenge? get currentChallenge =>
      _isCompleted || _currentStepIndex >= challenges.length
          ? null
          : challenges[_currentStepIndex];

  int get currentStepNumber =>
      _currentStepIndex >= challenges.length ? challenges.length : _currentStepIndex + 1;
  int get totalSteps => challenges.length;
  bool get isCompleted => _isCompleted;
  double get progress => _currentStepIndex / challenges.length;
  List<String> get completedChallengeWireNames => challenges
      .take(_isCompleted ? challenges.length : _currentStepIndex)
      .map((c) => c.wireName)
      .toList(growable: false);

  /// Phân tích frame khuôn mặt
  bool processFace(EkycFaceObservation face) {
    if (_isCompleted) return true;

    final challenge = currentChallenge;
    if (challenge == null) {
      _isCompleted = true;
      return true;
    }

    bool stepPassed = false;
    switch (challenge) {
      case LivenessChallenge.blink:
        final leftOpen = face.leftEyeOpenProbability ?? 1.0;
        final rightOpen = face.rightEyeOpenProbability ?? 1.0;
        // Cả 2 mắt nhắm hoặc chớp rõ rệt
        if (leftOpen < 0.25 && rightOpen < 0.25) {
          stepPassed = true;
        }
        break;

      case LivenessChallenge.turnLeft:
        final yaw = face.headEulerAngleY ?? 0.0;
        // Camera selfie (chưa lật gương trên ImageAnalysis): quay trái trả yaw > +18 độ.
        if (yaw > 18.0) {
          stepPassed = true;
        }
        break;

      case LivenessChallenge.turnRight:
        final yaw = face.headEulerAngleY ?? 0.0;
        // Camera selfie (chưa lật gương trên ImageAnalysis): quay phải trả yaw < -18 độ.
        if (yaw < -18.0) {
          stepPassed = true;
        }
        break;

      case LivenessChallenge.smile:
        final smileProb = face.smilingProbability ?? 0.0;
        if (smileProb > 0.65) {
          stepPassed = true;
        }
        break;
    }

    if (stepPassed) {
      _currentStepIndex++;
      if (_currentStepIndex >= challenges.length) {
        _isCompleted = true;
      }
      return true;
    }

    return false;
  }

  /// Kiểm tra xem khuôn mặt có nằm cân đối trong khung Oval hướng dẫn hay không
  bool isFaceInsideOval({
    required EkycFaceObservation face,
    required double previewWidth,
    required double previewHeight,
  }) {
    final box = face.boundingBox;
    final faceCenterX = box.left + box.width / 2.0;
    final faceCenterY = box.top + box.height / 2.0;

    final centerX = previewWidth / 2.0;
    final centerY = previewHeight / 2.0;

    final diffX = (faceCenterX - centerX).abs();
    final diffY = (faceCenterY - centerY).abs();

    // Dung sai cho phép lệch tâm tối đa 22% kích thước khung hình
    final inCenter =
        diffX < (previewWidth * 0.22) && diffY < (previewHeight * 0.22);
    final validSize =
        box.width > (previewWidth * 0.28) && box.width < (previewWidth * 0.85);

    return inCenter && validSize;
  }

  void reset() {
    _currentStepIndex = 0;
    _isCompleted = false;
  }
}
