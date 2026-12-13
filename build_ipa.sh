#!/bin/bash
set -euo pipefail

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
