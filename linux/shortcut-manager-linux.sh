#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
LAUNCHER_SH="$SCRIPT_DIR/antigravity-splash-linux.sh"
USER_APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
USER_DESKTOP_ENTRY="$USER_APPS_DIR/antigravity.desktop"
BACKUP_DIR="$ROOT_DIR/backup"
BACKUP_FILE="$BACKUP_DIR/antigravity.desktop.original"
DESKTOP_DIR=""

if command -v xdg-user-dir >/dev/null 2>&1; then
  DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
fi
if [[ -z "$DESKTOP_DIR" && -d "$HOME/Desktop" ]]; then
  DESKTOP_DIR="$HOME/Desktop"
fi
DESKTOP_FILE="${DESKTOP_DIR:+$DESKTOP_DIR/antigravity.desktop}"

ACTION="${1:-status}"
WITH_DESKTOP="${2:-}"

find_system_desktop_entry() {
  for cand in \
    "/usr/share/applications/antigravity.desktop" \
    "/usr/local/share/applications/antigravity.desktop" \
    "/var/lib/snapd/desktop/applications/antigravity_antigravity.desktop"; do
    if [[ -f "$cand" ]]; then
      echo "$cand"
      return 0
    fi
  done
  return 1
}

is_our_desktop_entry() {
  local f="$1"
  [[ -f "$f" ]] && grep -q "antigravity-splash-linux.sh" "$f" 2>/dev/null
}

extract_exec_binary() {
  local f="$1"
  local line
  line="$(grep -m1 '^Exec=' "$f" 2>/dev/null || true)"
  line="${line#Exec=}"
  python3 -c 'import shlex, sys; toks = shlex.split(sys.argv[1]); print(toks[0] if toks else "")' "$line" 2>/dev/null || true
}

extract_icon_value() {
  local f="$1"
  local line
  line="$(grep -m1 '^Icon=' "$f" 2>/dev/null || true)"
  echo "${line#Icon=}"
}

show_status() {
  echo ""
  echo "=== Antigravity Splash (Linux) 状态 ==="
  if is_our_desktop_entry "$USER_DESKTOP_ENTRY"; then
    echo "状态：已绑定启动动画 ($USER_DESKTOP_ENTRY)"
  else
    echo "状态：未绑定启动动画（保持原生启动）"
  fi
  if [[ -n "${DESKTOP_FILE:-}" && -f "$DESKTOP_FILE" ]]; then
    echo "桌面图标：$DESKTOP_FILE"
  fi
  if [[ -f "$BACKUP_FILE" ]]; then
    echo "原始备份：已保留 ($BACKUP_FILE)"
  fi
  echo ""
}

case "$ACTION" in
  status)
    show_status
    ;;
  bind)
    chmod +x "$LAUNCHER_SH" "$SCRIPT_DIR/antigravity_splash.py"

    SOURCE_DESKTOP=""
    if [[ -f "$BACKUP_FILE" ]]; then
      SOURCE_DESKTOP="$BACKUP_FILE"
    elif [[ -f "$USER_DESKTOP_ENTRY" ]] && ! is_our_desktop_entry "$USER_DESKTOP_ENTRY"; then
      mkdir -p "$BACKUP_DIR"
      cp "$USER_DESKTOP_ENTRY" "$BACKUP_FILE"
      SOURCE_DESKTOP="$BACKUP_FILE"
      echo "已备份原有用户 .desktop -> $BACKUP_FILE"
    else
      SOURCE_DESKTOP="$(find_system_desktop_entry || true)"
    fi

    TARGET_BIN=""
    ICON_NAME="antigravity"
    if [[ -n "$SOURCE_DESKTOP" && -f "$SOURCE_DESKTOP" ]]; then
      TARGET_BIN="$(extract_exec_binary "$SOURCE_DESKTOP")"
      PARSED_ICON="$(extract_icon_value "$SOURCE_DESKTOP")"
      if [[ -n "$PARSED_ICON" ]]; then
        ICON_NAME="$PARSED_ICON"
      fi
    fi

    if [[ -z "$TARGET_BIN" || ! -x "$TARGET_BIN" ]]; then
      for cand in \
        "/usr/share/antigravity/antigravity" \
        "/opt/antigravity/antigravity" \
        "/opt/Antigravity/antigravity" \
        "$HOME/.local/share/antigravity/Antigravity" \
        "$HOME/.local/share/antigravity/antigravity" \
        "/usr/bin/antigravity"; do
        if [[ -x "$cand" ]]; then
          TARGET_BIN="$cand"
          break
        fi
      done
    fi

    mkdir -p "$USER_APPS_DIR"
    if [[ -n "$TARGET_BIN" ]]; then
      EXEC_LINE="env ANTIGRAVITY_SPLASH_TARGET=\"$TARGET_BIN\" \"$LAUNCHER_SH\" %F"
    else
      EXEC_LINE="\"$LAUNCHER_SH\" %F"
    fi

    cat > "$USER_DESKTOP_ENTRY" <<EOF
[Desktop Entry]
Type=Application
Name=Antigravity
Comment=Antigravity with Welcome Splash Animation
Exec=$EXEC_LINE
Icon=$ICON_NAME
Terminal=false
Categories=Development;IDE;Utility;
StartupNotify=false
EOF

    if [[ "$WITH_DESKTOP" == "--desktop" && -n "${DESKTOP_FILE:-}" ]]; then
      mkdir -p "$DESKTOP_DIR"
      cp "$USER_DESKTOP_ENTRY" "$DESKTOP_FILE"
      chmod +x "$DESKTOP_FILE"
      if command -v gio >/dev/null 2>&1; then
        gio set "$DESKTOP_FILE" metadata::trusted true >/dev/null 2>&1 || true
      fi
      echo "已同步创建桌面图标：$DESKTOP_FILE"
    fi

    if command -v update-desktop-database >/dev/null 2>&1; then
      update-desktop-database "$USER_APPS_DIR" >/dev/null 2>&1 || true
    fi

    echo "绑定成功！从应用菜单或桌面启动 Antigravity 将自动播放启动动画。"
    show_status
    ;;
  restore)
    if [[ -f "$BACKUP_FILE" ]]; then
      mkdir -p "$USER_APPS_DIR"
      cp "$BACKUP_FILE" "$USER_DESKTOP_ENTRY"
      echo "已从备份还原：$USER_DESKTOP_ENTRY"
    elif is_our_desktop_entry "$USER_DESKTOP_ENTRY"; then
      rm -f "$USER_DESKTOP_ENTRY"
      echo "已移除用户级覆盖启动器，恢复系统默认 Antigravity 入口。"
    fi

    if [[ -n "${DESKTOP_FILE:-}" && -f "$DESKTOP_FILE" ]] && is_our_desktop_entry "$DESKTOP_FILE"; then
      rm -f "$DESKTOP_FILE"
      echo "已清理桌面快捷方式：$DESKTOP_FILE"
    fi

    if command -v update-desktop-database >/dev/null 2>&1; then
      update-desktop-database "$USER_APPS_DIR" >/dev/null 2>&1 || true
    fi

    show_status
    ;;
  *)
    echo "Usage: $0 [bind|restore|status] [--desktop]"
    exit 1
    ;;
esac
