#!/bin/bash
set -euo pipefail

echo "==> Fetching latest MoveKit 697-exercise database (CC BY 4.0)..."
if curl -fsSL "https://cdn.jsdelivr.net/gh/movekit-dev/exercise-database@main/data/exercises.json" -o Web/movekit-exercises.json.tmp; then
  mv Web/movekit-exercises.json.tmp Web/movekit-exercises.json
  echo "    Bundled Web/movekit-exercises.json ($(wc -c < Web/movekit-exercises.json) bytes)"
else
  rm -f Web/movekit-exercises.json.tmp
  echo "    Offline build detected — using bundled fallback (sync inside app when online)."
fi

echo "==> Checking XcodeGen..."
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing XcodeGen via Homebrew..."
  brew install xcodegen
fi

echo "==> Generating Xcode project..."
xcodegen generate

echo "==> Building unsigned ARM64 iOS app..."
rm -rf build AestheticModeON.ipa
xcodebuild \
  -project AestheticModeON.xcodeproj \
  -scheme AestheticModeON \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  AD_HOC_CODE_SIGNING_ALLOWED=NO \
  build

echo "==> Packaging AestheticModeON.ipa..."
mkdir -p build/Payload
cp -R build/DerivedData/Build/Products/Release-iphoneos/AestheticModeON.app build/Payload/
(cd build && zip -r -y ../AestheticModeON.ipa Payload)

echo ""
echo "DONE! Unsigned IPA ready for sideloading: $(pwd)/AestheticModeON.ipa"
