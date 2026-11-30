#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="release"
if [[ "${1:-}" == "--debug" ]]; then
  MODE="debug"
fi

APP_NAME="OpenKraken"
BUILD_DIR="$ROOT_DIR/build/app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

SWIFT_FLAGS=(-parse-as-library -target arm64-apple-macosx14.0)
if [[ "$(uname -m)" == "x86_64" ]]; then
  SWIFT_FLAGS=(-parse-as-library -target x86_64-apple-macosx14.0)
fi
if [[ "$MODE" == "release" ]]; then
  SWIFT_FLAGS+=(-O)
else
  SWIFT_FLAGS+=(-g)
fi

SDK_PATH="$(xcrun --show-sdk-path)"
SOURCES=()
while IFS= read -r -d '' f; do SOURCES+=("$f"); done < <(find "$ROOT_DIR/OpenKrakenKit/Sources/OpenKrakenCore" -name '*.swift' -print0)
while IFS= read -r -d '' f; do SOURCES+=("$f"); done < <(find "$ROOT_DIR/OpenKraken/Sources" -name '*.swift' -print0)

echo "Compiling ${#SOURCES[@]} Swift source files ($MODE)..."
swiftc "${SWIFT_FLAGS[@]}" \
  -sdk "$SDK_PATH" \
  -framework SwiftUI -framework AppKit -framework Foundation -framework UniformTypeIdentifiers \
  -o "$MACOS_DIR/$APP_NAME" \
  "${SOURCES[@]}"

cp "$ROOT_DIR/OpenKraken/Info.plist" "$CONTENTS/Info.plist"
cp "$ROOT_DIR/OpenKraken/Resources/AppIcon.icns" "$RES_DIR/AppIcon.icns"

echo "Built $APP_BUNDLE"
