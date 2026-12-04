#!/usr/bin/env python3
"""Antigravity Splash native Linux host using GTK 3 + WebKit2GTK (X11 & Wayland)."""

from __future__ import annotations

import fcntl
import json
import math
import os
import shlex
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import urlencode

LINUX_DIR = Path(__file__).resolve().parent
ROOT_DIR = LINUX_DIR.parent

_LOCK_FD: Optional[int] = None


def _expand_user_path(raw: str) -> str:
    return os.path.abspath(os.path.expanduser(os.path.expandvars(raw.strip())))


def _load_config() -> Dict[str, Any]:
    defaults: Dict[str, Any] = {
        "text": "Welcome Antigravity",
        "theme": "apple",
        "speed": 1.5,
        "windowMode": "auto",
        "width": 1360,
        "height": 840,
        "launchAntigravity": True,
        "antigravityExe": "",
        "antigravityLinux": "",
        "antigravityArgs": "--remote-debugging-port=0",
    }
    user_cfg = Path.home() / ".config" / "antigravity-splash" / "config.json"
    repo_cfg = ROOT_DIR / "config.json"
    cfg_path = user_cfg if user_cfg.is_file() else repo_cfg
    if cfg_path.is_file():
        try:
            loaded = json.loads(cfg_path.read_text(encoding="utf-8-sig"))
            if isinstance(loaded, dict):
                defaults.update(loaded)
        except Exception:
            pass
    return defaults


def _is_self_path(candidate: Path) -> bool:
    try:
        resolved = candidate.resolve()
        return resolved == Path(__file__).resolve() or LINUX_DIR.resolve() in resolved.parents or resolved == LINUX_DIR.resolve()
    except Exception:
        return False


def resolve_target_executable(config: Dict[str, Any]) -> Optional[str]:
    env_target = os.environ.get("ANTIGRAVITY_SPLASH_TARGET", "").strip()
    if env_target:
        p = Path(_expand_user_path(env_target))
        if p.is_file() and os.access(str(p), os.X_OK) and not _is_self_path(p):
            return str(p)

    candidates: List[str] = []
    linux_cfg = str(config.get("antigravityLinux") or "").strip()
    if linux_cfg:
        candidates.append(linux_cfg)

    exe_cfg = str(config.get("antigravityExe") or "").strip()
    if exe_cfg and ".exe" not in exe_cfg.lower() and "%" not in exe_cfg:
        candidates.append(exe_cfg)

    candidates.extend([
        "/usr/share/antigravity/antigravity",
        "/opt/antigravity/antigravity",
        "/opt/Antigravity/antigravity",
        str(Path.home() / ".local" / "share" / "antigravity" / "Antigravity"),
        str(Path.home() / ".local" / "share" / "antigravity" / "antigravity"),
        "/usr/local/bin/antigravity",
        "/usr/bin/antigravity",
        str(Path.home() / ".local" / "bin" / "antigravity"),
    ])

    which_hit = shutil.which("antigravity")
    if which_hit:
        candidates.append(which_hit)

    for raw in candidates:
        expanded = _expand_user_path(raw)
        p = Path(expanded)
        if p.is_file() and os.access(str(p), os.X_OK) and not _is_self_path(p):
            return str(p)
    return None


def build_launch_arguments(config_args: str, extra_args: List[str]) -> List[str]:
    cfg_tokens = shlex.split(config_args or "")
    has_cdp_in_extra = any("--remote-debugging-port" in a.lower() for a in extra_args)
    merged: List[str] = []
    for tok in cfg_tokens:
        if has_cdp_in_extra and tok.lower() == "--remote-debugging-port=0":
            continue
        merged.append(tok)
    merged.extend(extra_args)
    return merged


def launch_target_fallback(config: Dict[str, Any], extra_args: List[str]) -> Optional[subprocess.Popen]:
    exe = resolve_target_executable(config)
    if not exe:
        return None
    args = build_launch_arguments(str(config.get("antigravityArgs") or ""), extra_args)
    clean_env = os.environ.copy()
    clean_env.pop("ANTIGRAVITY_SPLASH_TARGET", None)
    return subprocess.Popen(
        [exe, *args],
        cwd=os.path.dirname(exe) or None,
        env=clean_env,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def acquire_single_instance_lock() -> bool:
    global _LOCK_FD
    lock_path = f"/tmp/antigravity-splash-{os.getuid()}.lock"
    try:
        fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        _LOCK_FD = fd
        return True
    except BlockingIOError:
        return False
    except OSError:
        return True


def _import_gtk_webkit():
    try:
        import gi  # type: ignore
    except ImportError as exc:
        raise RuntimeError("Missing PyGObject (gi)") from exc

    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")

    last_err: Optional[Exception] = None
    for webkit_ver in ("4.1", "4.0"):
        try:
            gi.require_version("WebKit2", webkit_ver)
            from gi.repository import Gdk, GLib, Gtk, WebKit2  # type: ignore
            return Gtk, Gdk, GLib, WebKit2
        except (ValueError, ImportError) as exc:
            last_err = exc

    raise RuntimeError(f"Missing WebKit2GTK (4.1 or 4.0): {last_err}")


def _print_dependency_help() -> None:
    msg = (
        "[antigravity-splash] GTK 3 / WebKit2GTK runtime not found.\n"
        "Install dependencies for your distribution:\n"
        "  Ubuntu/Debian: sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1\n"
        "  Fedora:        sudo dnf install python3-gobject gtk3 webkit2gtk4.1\n"
        "  Arch Linux:    sudo pacman -S python-gobject gtk3 webkit2gtk-4.1\n"
    )
    sys.stderr.write(msg)


def _read_saved_window_state() -> Optional[Dict[str, Any]]:
    xdg_cfg = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    state_path = Path(xdg_cfg) / "Antigravity" / "window_state.json"
    if not state_path.is_file():
        return None
    try:
        data = json.loads(state_path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except Exception:
        return None


def _probe_live_x11_window() -> Optional[Tuple[int, int, int, int]]:
    if not shutil.which("wmctrl"):
        return None
    try:
        out = subprocess.check_output(["wmctrl", "-lG"], stderr=subprocess.DEVNULL, text=True, timeout=0.4)
        best: Optional[Tuple[int, int, int, int]] = None
        best_area = 0
        for line in out.splitlines():
            parts = line.split(None, 7)
            if len(parts) < 8:
                continue
            x, y, w, h = int(parts[2]), int(parts[3]), int(parts[4]), int(parts[5])
            title = parts[7]
            if "antigravity" not in title.lower():
                continue
            if w < 320 or h < 240:
                continue
            area = w * h
            if area > best_area:
                best_area = area
                best = (x, y, w, h)
        return best
    except Exception:
        return None


class SplashLauncherApp:
    def __init__(self, Gtk, Gdk, GLib, WebKit2, config: Dict[str, Any], preview_only: bool, extra_args: List[str]):
        self.Gtk = Gtk
        self.Gdk = Gdk
        self.GLib = GLib
        self.WebKit2 = WebKit2
        self.config = config
        self.preview_only = preview_only
        self.extra_args = extra_args

        self.fade_in_started = False
        self.closing_started = False
        self.antigravity_launched = False
        self.had_window_before = False
        self.target_window_ready = False
        self.waiting_for_reveal = False
        self.launch_time: Optional[float] = None
        self.target_found_time: Optional[float] = None
        self.reveal_wait_start: Optional[float] = None
        self.launched_proc: Optional[subprocess.Popen] = None

        self.fade_timer_id: Optional[int] = None
        self.watch_timer_id: Optional[int] = None
        self.ready_fallback_id: Optional[int] = None
        self.failsafe_id: Optional[int] = None
        self.fading_in = True
        self.fade_start_ts = 0.0
        self.fade_duration_ms = 220.0
        self.fade_start_opacity = 0.0
        self._last_press: Optional[Tuple[int, int, int]] = None

        display = Gdk.Display.get_default()
        self.is_wayland = display is not None and "wayland" in type(display).__name__.lower()
        self.had_window_before = (not self.is_wayland) and (_probe_live_x11_window() is not None)
        self.target_window_ready = self.had_window_before

        x, y, w, h, edge_to_edge = self._compute_geometry(display)
        self.is_edge_to_edge = edge_to_edge

        self.window = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
        self.window.set_title("Antigravity Splash")
        self.window.set_decorated(False)
        self.window.set_resizable(False)
        self.window.set_skip_taskbar_hint(True)
        self.window.set_skip_pager_hint(True)
        self.window.set_keep_above(True)
        self.window.set_app_paintable(True)
        self.window.set_default_size(w, h)
        self.window.set_size_request(w, h)
        self.window.set_position(Gtk.WindowPosition.CENTER)

        screen = self.window.get_screen()
        rgba_visual = screen.get_rgba_visual() if screen is not None else None
        supports_rgba = rgba_visual is not None and screen is not None and screen.is_composited()
        if supports_rgba:
            self.window.set_visual(rgba_visual)

        if not self.is_wayland and x is not None and y is not None:
            self.window.move(x, y)

        css_radius = "0px" if (edge_to_edge or not supports_rgba) else "12px"
        css_provider = Gtk.CssProvider()
        css_provider.load_from_data(
            f"""
            window, .splash-shell {{
                background-color: #000000;
                border-radius: {css_radius};
            }}
            """.encode("utf-8")
        )
        Gtk.StyleContext.add_provider_for_screen(
            screen,
            css_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )

        self.shell_box = Gtk.Box()
        self.shell_box.get_style_context().add_class("splash-shell")
        self.window.add(self.shell_box)

        ucm = WebKit2.UserContentManager()
        ucm.register_script_message_handler("splash")
        ucm.connect("script-message-received::splash", self._on_splash_message)

        self.webview = WebKit2.WebView.new_with_user_content_manager(ucm)
        settings = self.webview.get_settings()
        settings.set_enable_developer_extras(False)
        settings.set_allow_file_access_from_file_urls(True)
        settings.set_allow_universal_access_from_file_urls(False)
        self.webview.set_background_color(Gdk.RGBA(0.0, 0.0, 0.0, 1.0))
        self.webview.connect("context-menu", lambda *_args: True)
        self.webview.connect("load-failed", self._on_load_failed)
        self.webview.connect("button-press-event", self._on_button_press)

        self.shell_box.pack_start(self.webview, True, True, 0)

        self.window.connect("key-press-event", self._on_key_press)
        self.window.connect("destroy", self._on_destroy)
        self.window.set_opacity(0.0)
        self.window.show_all()

        self.ready_fallback_id = GLib.timeout_add(650, self._on_ready_fallback)
        self.failsafe_id = GLib.timeout_add(16000, self._on_failsafe)

        self._load_page()

    def _compute_geometry(self, display) -> Tuple[Optional[int], Optional[int], int, int, bool]:
        monitor = display.get_primary_monitor() if display is not None else None
        if monitor is None and display is not None and display.get_n_monitors() > 0:
            monitor = display.get_monitor(0)

        wa = monitor.get_workarea() if monitor is not None else None
        full = monitor.get_geometry() if monitor is not None else None
        wa_x, wa_y = (wa.x, wa.y) if wa else (0, 0)
        wa_w, wa_h = (wa.width, wa.height) if wa else (1360, 840)
        full_w, full_h = (full.width, full.height) if full else (wa_w, wa_h)

        mode = str(self.config.get("windowMode") or "auto").lower()

        if mode == "auto":
            if not self.is_wayland:
                live = _probe_live_x11_window()
                if live:
                    lx, ly, lw, lh = live
                    edge = (abs(lw - full_w) <= 10 and abs(lh - full_h) <= 10) or (
                        abs(lw - wa_w) <= 10 and abs(lh - wa_h) <= 10
                    )
                    return lx, ly, lw, lh, edge

            state = _read_saved_window_state()
            if state:
                if state.get("isFullScreen"):
                    return (full.x if full else wa_x), (full.y if full else wa_y), full_w, full_h, True
                if state.get("isMaximized"):
                    return wa_x, wa_y, wa_w, wa_h, True
                sw = int(state.get("width") or 0)
                sh = int(state.get("height") or 0)
                if sw >= 320 and sh >= 240:
                    sx = int(state.get("x") or wa_x)
                    sy = int(state.get("y") or wa_y)
                    sw = min(sw, wa_w)
                    sh = min(sh, wa_h)
                    edge = (abs(sw - full_w) <= 10 and abs(sh - full_h) <= 10) or (
                        abs(sw - wa_w) <= 10 and abs(sh - wa_h) <= 10
                    )
                    return sx, sy, sw, sh, edge

        if mode == "workarea":
            return wa_x, wa_y, wa_w, wa_h, True

        if mode == "custom":
            cw = min(max(640, int(self.config.get("width") or 1360)), wa_w)
            ch = min(max(420, int(self.config.get("height") or 840)), wa_h)
            cx = wa_x + (wa_w - cw) // 2
            cy = wa_y + (wa_h - ch) // 2
            return cx, cy, cw, ch, False

        fit_w = min(max(int(wa_w * 0.78), 860), max(640, wa_w - 48))
        fit_h = int(fit_w * 10 / 16)
        if fit_h > wa_h - 48:
            fit_h = max(420, wa_h - 48)
            fit_w = int(fit_h * 16 / 10)
        fit_w = min(max(fit_w, 640), wa_w)
        fit_h = min(max(fit_h, 420), wa_h)
        fx = wa_x + (wa_w - fit_w) // 2
        fy = wa_y + (wa_h - fit_h) // 2
        return fx, fy, fit_w, fit_h, False

    def _load_page(self) -> None:
        index_html = (ROOT_DIR / "index.html").resolve()
        speed_raw = float(self.config.get("speed") or 1.5)
        speed_val = speed_raw if 0.5 <= speed_raw <= 3.0 else 1.5
        query = urlencode({
            "mode": "launcher",
            "text": str(self.config.get("text") or "Welcome Antigravity"),
            "theme": "google" if self.config.get("theme") == "google" else "apple",
            "speed": f"{speed_val:.2f}",
        })
        self.webview.load_uri(f"{index_html.as_uri()}?{query}")

    def _on_load_failed(self, *_args) -> bool:
        self._launch_target_if_needed()
        self._begin_fade_out_and_exit(bring_to_front=True, fast=True)
        return True

    def _on_key_press(self, _widget, event) -> bool:
        keyval = event.keyval
        if keyval in (self.Gdk.KEY_Escape, self.Gdk.KEY_space, self.Gdk.KEY_Return, self.Gdk.KEY_KP_Enter):
            self._launch_target_if_needed()
            self._begin_fade_out_and_exit(bring_to_front=True, fast=True)
            return True
        return False

    def _on_button_press(self, _widget, event) -> bool:
        if event.button != 1:
            return False
        if event.type == self.Gdk.EventType._2BUTTON_PRESS:
            self._launch_target_if_needed()
            self._begin_fade_out_and_exit(bring_to_front=True, fast=True)
            return True
        if event.type == self.Gdk.EventType.BUTTON_PRESS:
            self._last_press = (int(event.x_root), int(event.y_root), int(event.time))
        return False

    def _extract_js_message(self, js_result) -> str:
        try:
            if hasattr(js_result, "get_js_value"):
                return str(js_result.get_js_value().to_string())
            if hasattr(js_result, "get_value"):
                return str(js_result.get_value().to_string())
        except Exception:
            return ""
        return ""

    def _on_splash_message(self, _manager, js_result) -> None:
        msg = self._extract_js_message(js_result)
        if msg == "ready":
            if self.ready_fallback_id is not None:
                self.GLib.source_remove(self.ready_fallback_id)
                self.ready_fallback_id = None
            self._start_fade_in_if_needed()
        elif msg == "launch":
            self._launch_target_if_needed()
        elif msg == "reveal":
            self._launch_target_if_needed()
            self._request_smooth_reveal()
        elif msg == "done":
            self._launch_target_if_needed()
            if self.waiting_for_reveal:
                return
            self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
        elif msg == "drag":
            if not self.is_edge_to_edge:
                if self._last_press is not None:
                    rx, ry, ev_time = self._last_press
                    self.window.begin_move_drag(1, rx, ry, ev_time)
                else:
                    display = self.Gdk.Display.get_default()
                    seat = display.get_default_seat() if display else None
                    pointer = seat.get_pointer() if seat else None
                    if pointer:
                        _scr, rx, ry = pointer.get_position()
                        self.window.begin_move_drag(1, int(rx), int(ry), self.Gtk.get_current_event_time())

    def _on_ready_fallback(self) -> bool:
        self.ready_fallback_id = None
        self._start_fade_in_if_needed()
        return False

    def _on_failsafe(self) -> bool:
        self.failsafe_id = None
        self._launch_target_if_needed()
        self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
        return False

    def _start_fade_in_if_needed(self) -> None:
        if self.fade_in_started or self.closing_started:
            return
        self.fade_in_started = True
        self.fading_in = True
        self.fade_start_opacity = self.window.get_opacity()
        self.fade_duration_ms = 220.0
        self.fade_start_ts = time.monotonic()
        self._ensure_fade_timer()

    def _launch_target_if_needed(self) -> None:
        if self.antigravity_launched or self.preview_only or self.config.get("launchAntigravity") is False:
            return
        self.antigravity_launched = True
        self.launch_time = time.monotonic()
        self.launched_proc = launch_target_fallback(self.config, self.extra_args)
        if self.launched_proc is not None and self.watch_timer_id is None:
            self.watch_timer_id = self.GLib.timeout_add(120, self._on_watch_tick)

    def _request_smooth_reveal(self) -> None:
        if self.closing_started:
            return
        if self.preview_only or self.config.get("launchAntigravity") is False:
            self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
            return

        if not self.is_wayland and _probe_live_x11_window() is not None:
            self.target_window_ready = True
            self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
            return

        if not self.waiting_for_reveal:
            self.waiting_for_reveal = True
            self.reveal_wait_start = time.monotonic()
            if self.watch_timer_id is None:
                self.watch_timer_id = self.GLib.timeout_add(120, self._on_watch_tick)

    def _on_watch_tick(self) -> bool:
        if self.closing_started:
            self.watch_timer_id = None
            return False

        now = time.monotonic()
        if not self.target_window_ready:
            if not self.is_wayland and _probe_live_x11_window() is not None:
                self.target_window_ready = True
                self.target_found_time = now
            elif self.is_wayland and self.launch_time is not None and (now - self.launch_time) >= 1.2:
                self.target_window_ready = True
                self.target_found_time = now

        if self.waiting_for_reveal:
            waited = now - (self.reveal_wait_start or now)
            if self.target_window_ready:
                settled = now - (self.target_found_time or now)
                if self.had_window_before or settled >= 0.16:
                    self.watch_timer_id = None
                    self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
                    return False
            elif waited >= 1.8:
                self.watch_timer_id = None
                self._begin_fade_out_and_exit(bring_to_front=True, fast=False)
                return False

        return True

    def _begin_fade_out_and_exit(self, bring_to_front: bool, fast: bool) -> None:
        if self.closing_started:
            return
        self.closing_started = True
        for attr in ("ready_fallback_id", "watch_timer_id", "failsafe_id"):
            tid = getattr(self, attr)
            if tid is not None:
                self.GLib.source_remove(tid)
                setattr(self, attr, None)

        # 退出前严格取消置顶标志，防止 X11 窗口管理器误留在顶层
        self.window.set_keep_above(False)

        if bring_to_front and not self.preview_only and self.config.get("launchAntigravity") is not False:
            if not self.is_wayland and shutil.which("wmctrl"):
                try:
                    subprocess.Popen(
                        ["wmctrl", "-a", "Antigravity"],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
                except Exception:
                    pass

        self.fading_in = False
        self.fade_start_opacity = self.window.get_opacity()
        self.fade_duration_ms = 140.0 if fast else 380.0
        self.fade_start_ts = time.monotonic()
        self._ensure_fade_timer()

    def _ensure_fade_timer(self) -> None:
        if self.fade_timer_id is not None:
            self.GLib.source_remove(self.fade_timer_id)
        self.fade_timer_id = self.GLib.timeout_add(16, self._on_fade_tick)

    def _on_fade_tick(self) -> bool:
        elapsed_ms = (time.monotonic() - self.fade_start_ts) * 1000.0
        t = max(0.0, min(1.0, elapsed_ms / max(1.0, self.fade_duration_ms)))

        if self.fading_in:
            eased = 1.0 - math.pow(1.0 - t, 3.0)
            self.window.set_opacity(self.fade_start_opacity + (1.0 - self.fade_start_opacity) * eased)
            if t >= 1.0:
                self.window.set_opacity(1.0)
                self.fade_timer_id = None
                return False
            return True

        eased = (1.0 - math.cos(t * math.pi)) * 0.5 if self.fade_duration_ms > 200.0 else 1.0 - math.pow(1.0 - t, 2.0)
        self.window.set_opacity(max(0.0, self.fade_start_opacity * (1.0 - eased)))
        if t >= 1.0:
            self.fade_timer_id = None
            self.window.destroy()
            return False
        return True

    def _on_destroy(self, *_args) -> None:
        self.Gtk.main_quit()


def main() -> int:
    preview_only = False
    extra_args: List[str] = []
    for arg in sys.argv[1:]:
        if arg.lower() in ("--preview", "-p"):
            preview_only = True
        else:
            extra_args.append(arg)

    if not preview_only and not acquire_single_instance_lock():
        return 0

    config = _load_config()
    try:
        Gtk, Gdk, GLib, WebKit2 = _import_gtk_webkit()
    except RuntimeError:
        _print_dependency_help()
        if not preview_only and config.get("launchAntigravity") is not False:
            launch_target_fallback(config, extra_args)
            return 0
        return 1

    SplashLauncherApp(Gtk, Gdk, GLib, WebKit2, config, preview_only, extra_args)
    Gtk.main()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
