#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/packages/ekyc_sdk/android/src/main/kotlin/com/senhong/ekyc_sdk"
DST="$ROOT_DIR/mobile-android/core/ekyc/src/main/kotlin/com/senhong/ekyc_sdk"

mkdir -p "$DST/camera" "$DST/card" "$DST/nfc" "$DST/internal"

# Copy pure Android Kotlin files (zero io.flutter.* dependencies)
for f in \
  camera/BurstFrameSelector.kt \
  camera/CameraAttestationCollector.kt \
  camera/FaceFrameQualityAnalyzer.kt \
  camera/LivenessAnalyzer.kt \
  camera/ScreenBrightnessSession.kt \
  camera/YuvToJpegConverter.kt \
  card/CardFrameQualityAnalyzer.kt \
  nfc/CccdJmrtdSession.kt \
  nfc/NfcChipException.kt \
  internal/SafeTaskExecutor.kt; do
  cp "$SRC/$f" "$DST/$f"
done

echo "Synced 10 pure Kotlin eKYC/NFC engine files to $DST"
