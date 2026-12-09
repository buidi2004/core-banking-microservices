#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_ASSETS="$ROOT_DIR/mobile/assets"
NATIVE_RES="$ROOT_DIR/mobile-android/core/designsystem/src/main/res"
NATIVE_ASSETS="$ROOT_DIR/mobile-android/app/src/main/assets/senhong"

mkdir -p "$NATIVE_RES/font" "$NATIVE_RES/drawable-nodpi" "$NATIVE_ASSETS"

# 1. Sync Be Vietnam Pro fonts (Android res/font requires lowercase_underscore names)
cp "$FLUTTER_ASSETS/fonts/BeVietnamPro-Regular.ttf"  "$NATIVE_RES/font/be_vietnam_pro_regular.ttf"
cp "$FLUTTER_ASSETS/fonts/BeVietnamPro-Medium.ttf"   "$NATIVE_RES/font/be_vietnam_pro_medium.ttf"
cp "$FLUTTER_ASSETS/fonts/BeVietnamPro-SemiBold.ttf" "$NATIVE_RES/font/be_vietnam_pro_semibold.ttf"
cp "$FLUTTER_ASSETS/fonts/BeVietnamPro-Bold.ttf"     "$NATIVE_RES/font/be_vietnam_pro_bold.ttf"

# 2. Sync core brand marks into drawable-nodpi
for icon in senbank_logo.png senbank_lotus_isolated.png; do
  if [ -f "$FLUTTER_ASSETS/icons/$icon" ]; then
    cp "$FLUTTER_ASSETS/icons/$icon" "$NATIVE_RES/drawable-nodpi/$icon"
  fi
done

# 3. Sync 100% Flutter visual assets (icons, 3D service icons, hero/login/promo banners, Lottie)
#    keeping exact relative paths so Compose loads via file:///android_asset/senhong/...
rm -rf "$NATIVE_ASSETS/icons" "$NATIVE_ASSETS/images"
cp -r "$FLUTTER_ASSETS/icons" "$NATIVE_ASSETS/icons"
cp -r "$FLUTTER_ASSETS/images" "$NATIVE_ASSETS/images"

echo "Synced fonts + 100% Flutter visual assets ($(du -sh "$NATIVE_ASSETS" | cut -f1)) to $NATIVE_ASSETS"
