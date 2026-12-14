#!/bin/zsh
# Builds PioPio and assembles build/PioPio.app, signed with a development certificate.
# Signing with the same identity every time keeps the Accessibility permission across rebuilds.
# Override the identity with PIOPIO_SIGN_IDENTITY (use "-" for ad-hoc signing).
set -euo pipefail
cd "$(dirname "$0")"
# Universal binary, so the same .app runs on Apple silicon and Intel.
swift build -c release --arch arm64 --arch x86_64
APP=build/PioPio.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/PioPio" "$APP/Contents/MacOS/PioPio"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Turn the Xcode icon set into AppIcon.icns.
ICONSET=$(mktemp -d)/AppIcon.iconset
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  cp "Resources/AppIcon.appiconset/icon_$size.png" "$ICONSET/icon_${size}x${size}.png"
  cp "Resources/AppIcon.appiconset/icon_$((size * 2)).png" "$ICONSET/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"
# Compile the String Catalog into es.lproj (English is the development language: the keys).
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$APP/Contents/Resources"
mkdir -p "$APP/Contents/Resources/en.lproj"
if [[ -z "${PIOPIO_SIGN_IDENTITY:-}" ]]; then
  # First "Apple Development" identity in the keychain, or ad-hoc signing if there is none.
  PIOPIO_SIGN_IDENTITY=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
fi
IDENTITY="${PIOPIO_SIGN_IDENTITY:--}"
# Hardened Runtime, as required for notarization. Notarization also requires a secure
# timestamp already in the signature, but only a Developer ID signature can be
# notarized, and asking Apple for a timestamp needs network: keep local development
# builds offline-capable. Resolve the certificate name first, so passing the identity
# as a hash still works.
IDENTITY_NAME=""
if [[ "$IDENTITY" != "-" ]]; then
  IDENTITY_NAME=$(security find-identity -v -p codesigning | grep -iF "$IDENTITY" || true)
fi
if [[ "$IDENTITY_NAME" == *"Developer ID"* ]]; then
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
else
  codesign --force --options runtime --sign "$IDENTITY" "$APP"
fi
echo "Built: $PWD/$APP"
