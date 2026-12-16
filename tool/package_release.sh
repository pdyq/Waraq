#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(sed -n 's/^version: \([^+]*\).*/\1/p' pubspec.yaml)"
NAME="Waraq-${VERSION}-beta"
DIST="dist"
mkdir -p "${DIST}"

echo "Packaging ${NAME}"

if command -v fvm >/dev/null 2>&1; then
  FLUTTER=(fvm flutter)
else
  FLUTTER=(flutter)
fi

"${FLUTTER[@]}" analyze
"${FLUTTER[@]}" test
"${FLUTTER[@]}" build apk --release
cp build/app/outputs/flutter-apk/app-release.apk "${DIST}/${NAME}.apk"

# Public iOS artifact is unsigned: users sign it themselves with AltStore,
# Sideloadly or Xcode using their own Apple ID.
rm -rf build/ios/iphoneos/Runner.app
"${FLUTTER[@]}" build ios --release --no-codesign
STAGE="build/ipa-stage"
rm -rf "${STAGE}"
mkdir -p "${STAGE}/Payload"
cp -R build/ios/iphoneos/Runner.app "${STAGE}/Payload/Runner.app"
# Drop any leftover signing artefacts (and our development profile).
find "${STAGE}/Payload" -type d -name _CodeSignature -prune -exec rm -rf {} +
find "${STAGE}/Payload" -type f \( -name embedded.mobileprovision -o -name '*.xcent' \) -delete
rm -f "${DIST}/${NAME}.ipa"
(cd "${STAGE}" && zip -qry "../../${DIST}/${NAME}.ipa" Payload)
rm -rf "${STAGE}"

if command -v sha256sum >/dev/null 2>&1; then
  (cd "${DIST}" && sha256sum "${NAME}.apk" "${NAME}.ipa" > "${NAME}.sha256")
else
  (cd "${DIST}" && shasum -a 256 "${NAME}.apk" "${NAME}.ipa" > "${NAME}.sha256")
fi

echo
ls -lh "${DIST}/${NAME}".*
echo
cat "${DIST}/${NAME}.sha256"
echo
echo "Signed for local testing with: fvm flutter build ios --release"
