#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILT_APP="$SCRIPT_DIR/build/AntigravitySplash.app"
USER_APPS_DIR="$HOME/Applications"
INSTALLED_APP="$USER_APPS_DIR/Antigravity Splash.app"
DESKTOP_ALIAS="$HOME/Desktop/Antigravity Splash.app"
ACTION="${1:-status}"

usage() {
  cat <<'EOF'
Usage: ./shortcut-manager-macos.sh [bind|restore|status] [--desktop]
  bind     Build (if needed) and install "Antigravity Splash.app" into ~/Applications
           Add --desktop to also place a symlink on ~/Desktop
  restore  Remove installed "Antigravity Splash.app" and desktop shortcut (never modifies /Applications/Antigravity.app)
  status   Show current installation status
EOF
}

show_status() {
  echo ""
  echo "=== Antigravity Splash (macOS) 状态 ==="
  if [[ -d "$INSTALLED_APP" ]]; then
    echo "状态：已安装启动器 -> $INSTALLED_APP"
  else
    echo "状态：尚未安装到 ~/Applications"
  fi
  if [[ -e "$DESKTOP_ALIAS" || -L "$DESKTOP_ALIAS" ]]; then
    echo "桌面入口：$DESKTOP_ALIAS"
  fi
  echo "原版客户端（保持不动）：/Applications/Antigravity.app"
  echo ""
}

case "$ACTION" in
  status)
    show_status
    ;;
  bind)
    if [[ ! -d "$BUILT_APP" ]]; then
      "$SCRIPT_DIR/build-macos.sh"
    else
      # 同步最新 index.html 与 config.json
      cp "$ROOT_DIR/index.html" "$BUILT_APP/Contents/Resources/index.html"
      cp "$ROOT_DIR/config.json" "$BUILT_APP/Contents/Resources/config.json"
    fi

    mkdir -p "$USER_APPS_DIR"
    rm -rf "$INSTALLED_APP"
    cp -R "$BUILT_APP" "$INSTALLED_APP"

    if [[ "${2:-}" == "--desktop" ]]; then
      mkdir -p "$HOME/Desktop"
      rm -rf "$DESKTOP_ALIAS"
      ln -s "$INSTALLED_APP" "$DESKTOP_ALIAS"
      echo "已在桌面创建快捷方式：$DESKTOP_ALIAS"
    fi

    echo "绑定成功！你可以直接从访达 (~/Applications) 或将其拖到程序坞 (Dock) 启动 Antigravity。"
    show_status
    ;;
  restore)
    if [[ -d "$INSTALLED_APP" ]]; then
      rm -rf "$INSTALLED_APP"
      echo "已移除：$INSTALLED_APP"
    fi
    if [[ -e "$DESKTOP_ALIAS" || -L "$DESKTOP_ALIAS" ]]; then
      rm -rf "$DESKTOP_ALIAS"
      echo "已移除桌面入口：$DESKTOP_ALIAS"
    fi
    echo "还原完成！你的官方 /Applications/Antigravity.app 未受任何修改。"
    show_status
    ;;
  *)
    usage
    exit 1
    ;;
esac
