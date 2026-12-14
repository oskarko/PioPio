#!/bin/zsh
# Builds build/PioPio.app with Xcode: a universal binary (Apple silicon and Intel) with the
# Hardened Runtime, signed with a development certificate. The Xcode project is generated from
# project.yml by XcodeGen (brew install xcodegen) and is not kept in the repository.
# Signing with the same identity every time keeps the Accessibility permission across rebuilds.
# Override the identity with PIOPIO_SIGN_IDENTITY (use "-" for ad-hoc signing).
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v xcodegen >/dev/null; then
  echo "XcodeGen is needed to generate the Xcode project: brew install xcodegen" >&2
  exit 1
fi
xcodegen generate --quiet

if [[ -z "${PIOPIO_SIGN_IDENTITY:-}" ]]; then
  # First "Apple Development" identity in the keychain, or ad-hoc signing if there is none.
  PIOPIO_SIGN_IDENTITY=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
fi
IDENTITY="${PIOPIO_SIGN_IDENTITY:--}"
# Resolve the certificate name first, so passing the identity as a hash still works, and take
# the team from the certificate (its OU), which Xcode wants for a real identity.
IDENTITY_NAME=""
TEAM=""
if [[ "$IDENTITY" != "-" ]]; then
  IDENTITY_NAME=$(security find-identity -v -p codesigning | grep -iF "$IDENTITY" | head -1 | awk -F'"' '{print $2}' || true)
  if [[ -n "$IDENTITY_NAME" ]]; then
    TEAM=$(security find-certificate -c "$IDENTITY_NAME" -p | openssl x509 -noout -subject -nameopt multiline \
      | awk -F' = ' '/organizationalUnitName/ {print $2; exit}')
  fi
fi
# Notarization requires a secure timestamp, but only a Developer ID signature can be notarized,
# and asking Apple for a timestamp needs network: keep local development builds offline-capable.
if [[ "$IDENTITY_NAME" == *"Developer ID"* ]]; then
  TIMESTAMP="--timestamp"
else
  TIMESTAMP="--timestamp=none"
fi

# Always a clean build: an incremental one can embed a stale copy of the control extension.
xcodebuild -project PioPio.xcodeproj -scheme PioPio -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath build/DerivedData -quiet \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" DEVELOPMENT_TEAM="$TEAM" \
  OTHER_CODE_SIGN_FLAGS="$TIMESTAMP" \
  clean build

APP=build/PioPio.app
rm -rf "$APP"
ditto build/DerivedData/Build/Products/Release/PioPio.app "$APP"
echo "Built: $PWD/$APP"
