#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="$(awk '/^version:/ {print $2; exit}' pubspec.yaml)"
SYMBOL_ROOT="symbols/${VERSION}"
ANDROID_SYMBOLS="${SYMBOL_ROOT}/android"
IOS_SYMBOLS="${SYMBOL_ROOT}/ios"
WEB_OUT="build/web"

mkdir -p "$ANDROID_SYMBOLS" "$IOS_SYMBOLS"

BUILD_ANDROID=true
BUILD_WEB=true
BUILD_IOS=false

for arg in "$@"; do
  case "$arg" in
    --android-only) BUILD_WEB=false ;;
    --web-only) BUILD_ANDROID=false ;;
    --with-ios) BUILD_IOS=true ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

if [ "$BUILD_ANDROID" = true ]; then
  # Clear Flutter release snapshot intermediates alongside symbols so UP-TO-DATE
  # caching never leaves an empty symbols directory matching an earlier build.
  rm -rf "${ANDROID_SYMBOLS}" build/app/intermediates/flutter/release .dart_tool/flutter_build
  mkdir -p "${ANDROID_SYMBOLS}"
  echo "==> Building obfuscated Android AAB (symbols -> ${ANDROID_SYMBOLS})"
  flutter build appbundle --release \
    --target-platform android-arm,android-arm64 \
    --obfuscate \
    --split-debug-info="${ANDROID_SYMBOLS}"

  echo "==> Building obfuscated split Android APKs (armeabi-v7a, arm64-v8a)"
  flutter build apk --release \
    --target-platform android-arm,android-arm64 \
    --split-per-abi \
    --obfuscate \
    --split-debug-info="${ANDROID_SYMBOLS}"

  test -s "${ANDROID_SYMBOLS}/app.android-arm.symbols"
  test -s "${ANDROID_SYMBOLS}/app.android-arm64.symbols"
fi

if [ "$BUILD_WEB" = true ]; then
  echo "==> Building hardened Web release (${WEB_OUT})"
  flutter build web --release
  # Remove symbol files, source maps, and sourceMappingURL pragmas from public web output.
  find "${WEB_OUT}" -type f \( -name '*.symbols' -o -name '*.map' \) -delete
  python3 - <<'PY'
import pathlib, re
for js in pathlib.Path('build/web').rglob('*.js'):
    txt = js.read_text(encoding='utf-8', errors='ignore')
    cleaned = re.sub(r'\n?//#\s*sourceMappingURL=.*$', '', txt, flags=re.M)
    if cleaned != txt:
        js.write_text(cleaned, encoding='utf-8')
PY
fi

if [ "$BUILD_IOS" = true ]; then
  echo "==> Building obfuscated iOS release (no codesign; symbols -> ${IOS_SYMBOLS})"
  flutter build ios --release --no-codesign \
    --obfuscate \
    --split-debug-info="${IOS_SYMBOLS}"
fi

cat > "${SYMBOL_ROOT}/BUILD_MANIFEST.txt" <<EOF
app=BhaktiDhara
version=${VERSION}
built_at_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
android_abis=armeabi-v7a,arm64-v8a
android_symbols=${ANDROID_SYMBOLS}
ios_symbols=${IOS_SYMBOLS}
EOF

echo "==> Release build complete. Private debug symbols archived under ${SYMBOL_ROOT}/"
