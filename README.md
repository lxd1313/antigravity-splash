<div align="center">

# Antigravity Splash

**Windows / macOS / Linux 全平台无边框启动动画启动器 & 独立 HTML5 Canvas 开机欢迎动画**  
**A sleek macOS "hello"-inspired splash launcher & standalone HTML5 Canvas animation for Antigravity on Windows, macOS, and Linux**

[![Cross-Platform Check](https://github.com/lxd1313/antigravity-splash/actions/workflows/cross-platform-check.yml/badge.svg)](https://github.com/lxd1313/antigravity-splash/actions/workflows/cross-platform-check.yml)
[![Live Demo](https://img.shields.io/badge/Live%20Demo-Try%20Online-6366f1?style=flat)](https://lxd1313.github.io/antigravity-splash/)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-2ea44f?style=flat)](#快速上手windows--macos--linux)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

[✨ 在线体验 Live Demo](https://lxd1313.github.io/antigravity-splash/) · [简体中文](#简体中文) · [English](#english) · [Releases](https://github.com/lxd1313/antigravity-splash/releases)

<img src="docs/preview.gif" alt="Antigravity Splash Animation Preview" width="760" />

</div>

---

<a id="简体中文"></a>

## 简体中文

为 **Antigravity（Windows / macOS / Linux）** 打造的纯黑极简开机启动动画启动器：  
三端共用一套 **HTML5 Canvas** 动态手写渲染引擎与 `config.json` 配置，并各自提供轻量原生无边框宿主（Windows: `WinForms + WebView2` / macOS: `Swift + AppKit + WKWebView` / Linux: `Python + GTK3 + WebKit2GTK`），用流畅的开场动效吸收软件冷启动等待时间，让客户端界面顺滑自然地“迎面浮现”。

### ✨ 视觉效果分幕

| 关键阶段预览（Apple 极光虹彩默认主题） |
| :---: |
| <img src="docs/showcase.png" alt="4 Stages Showcase" width="760" /> |
| *左上：一笔画书法压感手写 · 右上：末笔顺势甩出流光 · 左下：五层同心虹彩轮廓 · 右下：逐层透视加速穿屏而出* |

<details>
<summary><b>🎨 查看两种内置主题配色对比（Apple 极光虹彩 vs Google 官方四色）</b></summary>
<br />
<div align="center">
<img src="docs/themes.png" alt="Theme Comparison: Apple vs Google" width="720" />
</div>
</details>

### 🚀 核心特性

- **一笔画动态压感手写**：全纯黑背景搭配柔光虹彩渐变字体与笔尖星芒，`Welcome Antigravity` 文字支持自定义英文内容。
- **末笔顺势流光转场**：流光弧线直接衔接最后一笔的实时坐标与切线方向甩出，精准落位至中央「A」字顶弧后展开五层同心轮廓。
- **透视加速穿屏切换**：五层光环由外向内依次放大冲出窗口四边，在最后一道光环掠出屏幕时丝滑渐隐，底层客户端界面自然浮现。
- **冷启动后台静默预热**：开场 `0.65s`（逻辑时间）即提前在后台静默拉起 `Antigravity.exe`，等待主窗口准备就绪后再完成穿屏淡出，避免白等加载。
- **零白屏 & 防置顶污染**：WebView2 首帧就绪触发 `ready` 后才从黑幕渐显；退出时严格剥离 `WS_EX_TOPMOST` 标志并将客户端置于普通窗口层最前（`HWND_NOTOPMOST` + `HWND_TOP`），确保切换到其他软件时正常遮挡，不会永久置顶。
- **单实例防双开（Mutex）**：短时间内重复双击图标不会拉起多个重叠动画窗。
- **高 DPI 无边框自适应**：默认 `windowMode: "auto"`，自动对齐当前已打开或上次保存的 Antigravity 窗口尺寸、位置与最大化状态（读取 `%APPDATA%\Antigravity\window_state.json`）。
- **一键绑定桌面图标（可随时还原）**：提供 `一键绑定桌面图标.cmd` / `一键还原桌面图标.cmd`，仅修改当前用户桌面的 `Antigravity.lnk` 并自动将原快捷方式备份到 `backup/`，不改动官方安装目录和开始菜单。

### 📦 快速上手（Windows / macOS / Linux）

#### 🪟 Windows（下载即用，推荐）
- **环境要求**：Windows 10 / 11 (x64)、已安装 Antigravity、Microsoft Edge WebView2 Runtime（Win11 默认自带）。
1. 下载本仓库或前往 [Releases](https://github.com/lxd1313/antigravity-splash/releases) 下载压缩包，解压到任意长期保留的目录（**绑定桌面图标后请勿随意移动或删除该目录**）。
2. 双击运行 **`一键绑定桌面图标.cmd`**：
   - 自动将原桌面 `Antigravity.lnk` 备份到 `backup/Antigravity.desktop.original.lnk`；
   - 将桌面 `Antigravity` 图标改为经由 `AntigravityLauncher.exe` 启动（保留原名称与原图标）。
3. 以后直接双击桌面 **`Antigravity`** 即可；如需还原，双击 **`一键还原桌面图标.cmd`**。
- **独立预览**：`.\AntigravityLauncher.exe --preview`

#### 🍎 macOS（Swift 原生 `WKWebView` 应用包）
- **环境要求**：macOS 12+、已安装 Antigravity、Xcode Command Line Tools（若无 `swiftc` 可运行 `xcode-select --install`）。
1. 克隆仓库后赋予脚本执行权限并编译：
   ```bash
   chmod +x macos/*.sh
   ./macos/build-macos.sh          # 支持传入 --universal 构建 arm64+x86_64 通用二进制
   ```
2. 一键安装到 `~/Applications/Antigravity Splash.app`（自动复用官方 `.icns` 图标，**绝不破坏原版 `/Applications/Antigravity.app` 签名**）：
   ```bash
   ./macos/shortcut-manager-macos.sh bind --desktop   # 去掉 --desktop 则仅安装到 ~/Applications
   ```
3. 可将 **`Antigravity Splash.app`** 拖入程序坞（Dock）或双击桌面快捷入口启动；如需移除并还原：
   ```bash
   ./macos/shortcut-manager-macos.sh restore
   ```
- **独立预览**：`./macos/antigravity-splash-macos.sh --preview`

#### 🐧 Linux（GTK 3 + WebKit2GTK，兼容 X11 与 Wayland）
- **环境要求**：Python 3、PyGObject 与 WebKit2GTK（同时兼容 `4.1` 与 `4.0` API）：
  - **Ubuntu / Debian**：`sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1`（旧版系统可换 `gir1.2-webkit2-4.0`）
  - **Fedora**：`sudo dnf install python3-gobject gtk3 webkit2gtk4.1`
  - **Arch Linux**：`sudo pacman -S python-gobject gtk3 webkit2gtk-4.1`
1. 赋予脚本执行权限并绑定用户级启动器（写入 `~/.local/share/applications/antigravity.desktop`，**无需 sudo，自动识别原客户端路径并保留原图标**）：
   ```bash
   chmod +x linux/*.sh linux/*.py
   ./linux/shortcut-manager-linux.sh bind --desktop
   ```
2. 如需还原默认启动方式：
   ```bash
   ./linux/shortcut-manager-linux.sh restore
   ```
- **独立预览**：`./linux/antigravity-splash-linux.sh --preview`

#### 🌐 在线体验 & 通用网页预览（任意平台浏览器）
- **免下载在线试玩**：直接访问 [**Live Demo**](https://lxd1313.github.io/antigravity-splash/)；
- **本地离线预览**：直接打开根目录 `index.html`。鼠标移到底部可呼出极简控制栏（播放/暂停、重播、切倍速、实时修改欢迎语、切换 `Apple 虹彩 / Google 四色` 与全屏）。

### ⌨️ 播放快捷键

| 操作 | 效果 |
| :--- | :--- |
| 按住窗口左键拖动 | 移动启动动画窗口位置 |
| `Esc` / `Space` / `Enter` 或 **双击窗口** | 立即跳过动画并淡出显示 Antigravity 客户端 |

### ⚙️ 个性化配置（`config.json`）

直接修改根目录下的 `config.json` 即可生效，**无需重新编译**：

```json
{
  "text": "Welcome Antigravity",
  "theme": "apple",
  "speed": 1.5,
  "windowMode": "auto",
  "width": 1360,
  "height": 840,
  "launchAntigravity": true,
  "antigravityExe": "%LOCALAPPDATA%\\Programs\\Antigravity\\Antigravity.exe",
  "antigravityArgs": "--remote-debugging-port=0"
}
```

| 配置项 | 说明 |
| :--- | :--- |
| `text` | 开场手写欢迎语（支持英文大小写，例如 `"Welcome Developer"`）。 |
| `theme` | 图标霓虹配色：`"apple"`（默认，柔光虹彩）或 `"google"`（官方四色霓虹）。 |
| `speed` | 播放倍速，范围 `0.5` ~ `3.0`；默认 `1.5`（动画主体约 `7.5s`），`1.0` 为原始 `11.2s`。 |
| `windowMode` | `"auto"`（默认，对齐客户端真实位置尺寸）、`"fit"`（屏幕比例居中圆角大窗）、`"workarea"`（铺满任务栏上方工作区）、`"custom"`（按下方宽高居中）。 |
| `width` / `height` | 仅在 `windowMode` 为 `"custom"` 时生效的窗口逻辑宽高。 |
| `launchAntigravity` | 是否在动画期间真实拉起目标客户端（设为 `false` 等同于纯预览模式）。 |
| `antigravityExe` | 目标程序路径，支持环境变量（Windows 默认 `%LOCALAPPDATA%\Programs\Antigravity\Antigravity.exe`；macOS/Linux 会自动忽略 Windows 路径并探测本机安装）。 |
| `antigravityMac` / `antigravityLinux` | *(可选)* 分别显式指定 macOS `.app` 或 Linux 可执行文件路径，优先级高于自动探测。 |
| `antigravityArgs` | 附加启动参数，默认携带 `--remote-debugging-port=0` 兼容调试端口插件；外部传入启动器的参数也会一并透传。 |

### 🛠️ 从源码编译

- **Windows**（自带 `.NET Framework 4.8` `csc.exe`，无需 Visual Studio）：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\build.ps1
  ```
- **macOS**（Swift 5 + AppKit + WKWebView）：
  ```bash
  ./macos/build-macos.sh
  ```
- **Linux**：Python 脚本直接解释运行，无需提前编译。

> macOS 与 Linux 端也支持在 `~/.config/antigravity-splash/config.json` 放置个人配置覆盖仓库默认的 `config.json`。

### 📁 目录结构

```text
antigravity-splash/
├── index.html                        # 跨平台 HTML5 Canvas 动画主引擎
├── config.json                       # 跨平台共用默认配置
├── AntigravityLauncher.cs / .exe     # Windows WinForms + WebView2 启动器
├── build.ps1 / shortcut-manager.ps1  # Windows 编译与桌面快捷方式管理
├── 一键绑定桌面图标.cmd / 一键还原... # Windows 快捷批处理入口
├── antigravity.ico / *.dll           # Windows 图标与 WebView2 运行时互操作程序集
├── macos/                            # macOS 原生 Swift 启动器、Info.plist 与打包绑定脚本
├── linux/                            # Linux 原生 GTK3+WebKit2GTK 启动器与 XDG 绑定脚本
├── .github/workflows/                # 三端 CI 编译与 Xvfb 冒烟测试工作流
└── docs/                             # README 展示截图与动图
```

### ⚠️ 免责声明

本项目为**非官方开源桌面启动动画工具**，仓库中仅包含独立编写的动画网页、C# 启动器外壳与辅助脚本，**不包含任何 Antigravity 客户端本体程序文件**。  
Antigravity 及其图标商标归 Google LLC 所有；"hello" 开场手写与极光色彩设计灵感致敬 Apple Inc.。

### 📄 开源协议

基于 [MIT License](LICENSE) 开源。

---

<a id="english"></a>

## English

A minimalist dark-mode splash screen launcher & standalone HTML5 Canvas animation built for **Antigravity on Windows, macOS, and Linux**, pairing a shared Canvas calligraphy renderer with lightweight native borderless hosts (`WinForms + WebView2` / `Swift + AppKit + WKWebView` / `GTK3 + WebKit2GTK`) to smoothly cover cold-start loading time.

### ✨ Highlights

- **Cursive Neon Calligraphy with Dynamic Pressure**: Smooth single-stroke glowing handwriting (`Welcome Antigravity` or any custom ASCII text) with a shimmering tip spark.
- **Continuous Ribbon Transition**: Launches directly from the real-time endpoint and tangent of the last handwritten stroke into the apex of the 5-layer concentric **"A"** outline.
- **Perspective Fly-Through Reveal**: All 5 concentric rings accelerate outward from outer to inner beyond the screen edges while gently fading out into the ready client window beneath.
- **Background Pre-Warming & Zero White Flash**: Waits for the WebView2 `ready` signal before fading in (`220ms`), silently launches `Antigravity.exe` early at `0.65s` (timeline time), and waits for the main window to settle before fading out.
- **Z-Order Safe (No Stuck TopMost)**: Strips any inherited `WS_EX_TOPMOST` flag and places the launched client at the top of the normal window band (`HWND_NOTOPMOST` + `HWND_TOP`), so switching to other apps works normally.
- **Single-Instance Guard**: Uses a named `Mutex` (`Local\AntigravitySplashLauncher_SingleInstance`) to prevent overlapping splash windows on rapid double-clicks.
- **High-DPI Auto Window Matching**: `windowMode: "auto"` reads an active window or `%APPDATA%\Antigravity\window_state.json` to match size, coordinates, and maximized state across monitors.
- **One-Click Desktop Shortcut Binding & Restore**: Includes `.cmd` / PowerShell helpers to safely back up and swap your Desktop `Antigravity.lnk` without touching Start Menu shortcuts or installation directories.

### 📦 Quick Start

#### Windows
1. Download the repository or grab the zip from [Releases](https://github.com/lxd1313/antigravity-splash/releases) into a permanent folder.
2. Double-click **`一键绑定桌面图标.cmd`** (or run `powershell -ExecutionPolicy Bypass -File .\shortcut-manager.ps1 -Action bind`) to back up your Desktop `Antigravity.lnk` and bind it to `AntigravityLauncher.exe`.
3. Preview without launching the IDE: `.\AntigravityLauncher.exe --preview`.

#### macOS (Swift + AppKit + WKWebView)
- Requirements: macOS 12+, Antigravity, Xcode Command Line Tools (`xcode-select --install`).
  ```bash
  chmod +x macos/*.sh
  ./macos/build-macos.sh                          # add --universal for arm64 + x86_64
  ./macos/shortcut-manager-macos.sh bind --desktop # installs into ~/Applications without touching /Applications/Antigravity.app
  ./macos/antigravity-splash-macos.sh --preview   # preview only
  # To uninstall: ./macos/shortcut-manager-macos.sh restore
  ```

#### Linux (Python 3 + GTK 3 + WebKit2GTK, X11 & Wayland)
- Requirements: PyGObject + WebKit2GTK (`4.1` or `4.0`):
  - Ubuntu/Debian: `sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1`
  - Fedora: `sudo dnf install python3-gobject gtk3 webkit2gtk4.1`
  - Arch Linux: `sudo pacman -S python-gobject gtk3 webkit2gtk-4.1`
  ```bash
  chmod +x linux/*.sh linux/*.py
  ./linux/shortcut-manager-linux.sh bind --desktop # installs user-level ~/.local/share/applications/antigravity.desktop (no sudo)
  ./linux/antigravity-splash-linux.sh --preview    # preview only
  # To revert: ./linux/shortcut-manager-linux.sh restore
  ```

#### Live Demo & Browser Preview
Try it right away in your browser at [**Live Demo**](https://lxd1313.github.io/antigravity-splash/), or open `index.html` locally and hover near the bottom to reveal live controls.

### ⌨️ Controls

| Action | Behavior |
| :--- | :--- |
| Left-drag anywhere | Move the borderless splash window |
| `Esc` / `Space` / `Enter` or **Double-click** | Skip animation immediately and reveal Antigravity |

### ⚙️ Configuration (`config.json`)

Edit `config.json` directly (no rebuild required):

- `text`: Custom greeting phrase (e.g., `"Welcome Developer"`).
- `theme`: `"apple"` (default iridescent glow) or `"google"` (4-color neon rings).
- `speed`: Playback multiplier from `0.5` to `3.0` (default `1.5`, ~`7.5s` main animation; `1.0` = `11.2s`).
- `windowMode`: `"auto"` (match Antigravity window state), `"fit"` (comfortable centered rounded window), `"workarea"` (fill above taskbar), or `"custom"` (`width` x `height`).
- `launchAntigravity`: `true` or `false`.
- `antigravityExe`: Target executable path (supports env vars on Windows; macOS/Linux automatically ignore Windows defaults and auto-detect local installs).
- `antigravityMac` / `antigravityLinux`: *(Optional)* Explicit path overrides for macOS `.app` or Linux binary; both platforms also read `~/.config/antigravity-splash/config.json` if present.
- `antigravityArgs`: Extra CLI arguments forwarded to the executable (defaults to `--remote-debugging-port=0`; external CLI args passed to the launcher are appended automatically).

### 🛠️ Build from Source

Uses the built-in `.NET Framework 4.8` C# compiler (`csc.exe`, C# 5 syntax compatible) on Windows:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

### ⚠️ Disclaimer

This project is an **unofficial, third-party open-source splash launcher**. It only distributes standalone HTML/JS animation code, a C# launcher wrapper, and helper scripts — **no Antigravity application binaries are included**.  
Antigravity and its logo belong to Google LLC. The calligraphy aesthetic is inspired by Apple's classic "hello" welcome experience.

### 📄 License

Released under the [MIT License](LICENSE).
