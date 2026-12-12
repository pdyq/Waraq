#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

SKIP_DATA=0
SKIP_TESTS=0
for arg in "$@"; do
  case "$arg" in
    --skip-data) SKIP_DATA=1 ;;
    --skip-tests) SKIP_TESTS=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

if ! command -v fvm >/dev/null 2>&1; then
  cat >&2 <<'MSG'
fvm is not installed.

Install the toolchain first (see README "Setup"):
  brew tap leoafarias/fvm
  brew install fvm
  xcode-select -s /Applications/Xcode.app/Contents/Developer   # iOS only
  brew install cocoapods                                        # iOS only
  brew install --cask android-studio                            # Android only

Then re-run: ./tool/bootstrap.sh
MSG
  exit 1
fi

if [ ! -x .fvm/flutter_sdk/bin/flutter ]; then
  echo "Installing the Flutter SDK pinned in .fvmrc"
  fvm install
fi

FLUTTER_VERSION="$(fvm flutter --version | head -n 1)"
echo "Using $FLUTTER_VERSION"

if [ ! -d android ] || [ ! -d ios ]; then
  echo "Generating android/ and ios/ platform folders"
  TMP="$(mktemp -d)"
  fvm flutter create \
    --org app.waraq \
    --project-name waraq \
    --platforms android,ios \
    --template app \
    "${TMP}/waraq" >/dev/null
  cp -R "${TMP}/waraq/android" ./android
  cp -R "${TMP}/waraq/ios" ./ios
  cp "${TMP}/waraq/.metadata" ./.metadata
  rm -rf "${TMP}"

  if [ -f android/app/build.gradle.kts ]; then
    sed -i '' -e 's/minSdk = flutter.minSdkVersion/minSdk = 26/' android/app/build.gradle.kts
  fi
  if [ -f android/app/build.gradle ]; then
    sed -i '' -e 's/minSdkVersion flutter.minSdkVersion/minSdkVersion 26/' android/app/build.gradle
  fi

  if [ -f android/app/src/main/AndroidManifest.xml ]; then
    sed -i '' -e 's/android:label="[^"]*"/android:label="Waraq"/' \
      android/app/src/main/AndroidManifest.xml
  fi

  sed -i '' -e 's/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]*;/IPHONEOS_DEPLOYMENT_TARGET = 15.0;/g' \
    ios/Runner.xcodeproj/project.pbxproj
  if [ -f ios/Podfile ]; then
    sed -i '' -e "s/# platform :ios, .*/platform :ios, '15.0'/" ios/Podfile
  fi
  if [ -f ios/Runner/Info.plist ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Waraq" ios/Runner/Info.plist 2>/dev/null || true
  fi
fi

fvm flutter pub get
fvm flutter gen-l10n

if [ "${SKIP_DATA}" -eq 0 ] && [ ! -f assets/qvp/atlas.qva ]; then
  ./tool/fetch_pages.sh
fi

if [ "${SKIP_DATA}" -eq 0 ] && [ ! -f assets/qvp/search_index.json ] && [ -d .cache/qvp/sidecars ]; then
  fvm dart run tool/build_search_index.dart
fi

if [ "${SKIP_DATA}" -eq 0 ] && [ -f assets/qvp/search_index.json ]; then
  fvm dart run tool/verify_data.dart
fi

if [ "${SKIP_TESTS}" -eq 0 ]; then
  fvm flutter analyze
  fvm flutter test
fi

cat <<'MSG'

Bootstrap complete.

Run on your phone:
  fvm flutter devices
  fvm flutter run -d <device-id> --dart-define=WARAQ_API=https://<your-worker>.workers.dev

Without WARAQ_API the mushaf and search still work; translation, tafsir and audio stay offline.
MSG
