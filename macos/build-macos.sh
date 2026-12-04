#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
APP_BUNDLE="$BUILD_DIR/AntigravitySplash.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"
BIN_PATH="$MACOS_DIR/AntigravitySplash"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc not found. Please install Xcode Command Line Tools:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

echo "Compiling AntigravitySplash.swift..."
SWIFT_FLAGS=(-O -framework AppKit -framework WebKit -framework CoreGraphics)

# 支持传入 --universal 构建 arm64 + x86_64 通用二进制，默认按当前主机架构原生构建
if [[ "${1:-}" == "--universal" ]]; then
  TMP_ARM="$BUILD_DIR/AntigravitySplash-arm64"
  TMP_X64="$BUILD_DIR/AntigravitySplash-x86_64"
  swiftc "${SWIFT_FLAGS[@]}" -target arm64-apple-macos12.0 "$SCRIPT_DIR/AntigravitySplash.swift" -o "$TMP_ARM"
  swiftc "${SWIFT_FLAGS[@]}" -target x86_64-apple-macos12.0 "$SCRIPT_DIR/AntigravitySplash.swift" -o "$TMP_X64"
  lipo -create -output "$BIN_PATH" "$TMP_ARM" "$TMP_X64"
  rm -f "$TMP_ARM" "$TMP_X64"
else
  swiftc "${SWIFT_FLAGS[@]}" "$SCRIPT_DIR/AntigravitySplash.swift" -o "$BIN_PATH"
fi

chmod +x "$BIN_PATH"

cp "$SCRIPT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ROOT_DIR/index.html" "$RES_DIR/index.html"
cp "$ROOT_DIR/config.json" "$RES_DIR/config.json"

# 如果本机已安装 Antigravity.app，自动复用其原版 .icns 图标
ICON_COPIED=0
for APP_CANDIDATE in "/Applications/Antigravity.app" "$HOME/Applications/Antigravity.app"; do
  if [[ -d "$APP_CANDIDATE/Contents/Resources" ]]; then
    ICNS_FILE="$(find "$APP_CANDIDATE/Contents/Resources" -maxdepth 1 -name '*.icns' | head -n 1 || true)"
    if [[ -n "$ICNS_FILE" && -f "$ICNS_FILE" ]]; then
      cp "$ICNS_FILE" "$RES_DIR/AppIcon.icns"
      ICON_COPIED=1
      break
    fi
  fi
done

# 仅做本地临时 ad-hoc 签名，避免运行 Gatekeeper / 资源读取提示异常
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

echo "Build succeeded: $APP_BUNDLE"
if [[ "$ICON_COPIED" -eq 1 ]]; then
  echo "Bundled official Antigravity AppIcon.icns."
fi
echo "Preview tip: open -n \"$APP_BUNDLE\" --args --preview"
echo "Or run CLI:  \"$BIN_PATH\" --preview"
