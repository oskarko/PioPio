#!/bin/zsh
# Builds PioPio and assembles build/PioPio.app, signed with a development certificate.
# Signing with the same identity every time keeps the Accessibility permission across rebuilds.
# Override the identity with PIOPIO_SIGN_IDENTITY (use "-" for ad-hoc signing).
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
APP=build/PioPio.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/PioPio "$APP/Contents/MacOS/PioPio"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Compile the String Catalog into es.lproj (English is the development language: the keys).
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$APP/Contents/Resources"
mkdir -p "$APP/Contents/Resources/en.lproj"
if [[ -z "${PIOPIO_SIGN_IDENTITY:-}" ]]; then
  # First "Apple Development" identity in the keychain, or ad-hoc signing if there is none.
  PIOPIO_SIGN_IDENTITY=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
fi
IDENTITY="${PIOPIO_SIGN_IDENTITY:--}"
codesign --force --sign "$IDENTITY" "$APP"
echo "Built: $PWD/$APP"
