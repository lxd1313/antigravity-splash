<div align="center">

# Antigravity Splash

**Windows 原生无边框启动动画启动器 & 独立 HTML5 Canvas 开机欢迎动画**  
**A sleek macOS "hello"-inspired splash launcher & standalone HTML5 Canvas animation for Antigravity on Windows**

[简体中文](#简体中文) · [English](#english) · [Releases](https://github.com/lxd1313/antigravity-splash/releases)

<img src="docs/preview.gif" alt="Antigravity Splash Animation Preview" width="760" />

</div>

---

<a id="简体中文"></a>

## 简体中文

为 Windows 版 **Antigravity** 打造的纯黑极简开机启动动画启动器：  
结合 **C# (WinForms + WebView2)** 原生宿主窗口与 **HTML5 Canvas** 动态手写渲染引擎，用流畅的开场动效吸收软件冷启动等待时间，让客户端界面顺滑自然地“迎面浮现”。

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

### 📦 快速上手

#### 环境要求
- **系统**：Windows 10 / Windows 11 (x64)
- **客户端**：已安装 Antigravity
- **运行库**：Microsoft Edge WebView2 Runtime（Windows 11 默认内置，Windows 10 如缺失可从[微软官网](https://developer.microsoft.com/en-us/microsoft-edge/webview2/)安装 Evergreen 运行时）

#### 1. 下载即用（推荐）
1. 下载本仓库或前往 [Releases](https://github.com/lxd1313/antigravity-splash/releases) 下载压缩包，解压到任意长期保留的目录（**注意：绑定桌面图标后请勿随意移动或删除该目录**）。
2. 双击运行 **`一键绑定桌面图标.cmd`**：
   - 脚本会自动把你桌面原有的 `Antigravity` 快捷方式备份到 `backup/Antigravity.desktop.original.lnk`；
   - 随后将桌面 `Antigravity` 快捷方式指向 `AntigravityLauncher.exe`（保留原名称与原图标）。
3. 以后像往常一样直接双击桌面上的 **`Antigravity`** 图标，即可先播放开场动画再无缝进入客户端。
4. 如需恢复直开原版，随时双击 **`一键还原桌面图标.cmd`** 即可从备份一键还原。

#### 2. 独立预览与网页调试模式
- **仅预览启动器窗口**（不启动真实客户端）：
  ```powershell
  .\AntigravityLauncher.exe --preview
  ```
- **仅在浏览器中预览 / 实时调参**：直接双击打开 `index.html`，鼠标移到底部可呼出极简控制栏（支持播放/暂停、重播、切倍速、实时修改欢迎语、切换 `Apple 虹彩 / Google 四色` 与全屏）。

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
| `antigravityExe` | 目标程序路径，支持环境变量（默认 `%LOCALAPPDATA%\Programs\Antigravity\Antigravity.exe`）。 |
| `antigravityArgs` | 附加启动参数，默认携带 `--remote-debugging-port=0` 兼容调试端口插件；外部传入启动器的参数也会一并透传。 |

### 🛠️ 从源码编译

Windows 10 / 11 自带 `.NET Framework 4.8` 编译器（`csc.exe`），无需安装 Visual Studio 即可在 PowerShell 中直接编译：

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

> 若修改 `AntigravityLauncher.cs`，请注意脚本基于 `.NET Framework 4.8` 默认 C# 5 编译器语法构建。

### 📁 目录结构

```text
antigravity-splash/
├── AntigravityLauncher.cs            # C# WinForms + WebView2 启动器源码
├── AntigravityLauncher.exe           # 预编译启动器可执行文件 (x64)
├── index.html                        # HTML5 Canvas 动画主引擎（支持独立浏览器运行）
├── config.json                       # 启动器外部配置文件
├── build.ps1                         # 基于 csc.exe 的一键编译脚本
├── shortcut-manager.ps1              # 桌面快捷方式绑定 / 还原 / 状态检查脚本
├── 一键绑定桌面图标.cmd               # 绑定桌面 Antigravity 图标批处理入口
├── 一键还原桌面图标.cmd               # 还原原始桌面图标批处理入口
├── antigravity.ico                   # 启动器 EXE 图标资源
├── Microsoft.Web.WebView2.*.dll      # WebView2 运行时托管互操作程序集
├── WebView2Loader.dll                # WebView2 原生加载器 (x64)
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

A minimalist dark-mode splash screen launcher & standalone HTML5 Canvas animation built for **Antigravity on Windows**, combining a lightweight **C# (WinForms + WebView2)** borderless host with custom cursive calligraphy rendering to seamlessly cover cold-start loading time.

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

#### Requirements
- Windows 10 / 11 (x64)
- Antigravity installed on your machine
- Microsoft Edge WebView2 Runtime (built into Windows 11; available via Microsoft's Evergreen installer on Windows 10)

#### Setup
1. Clone this repository or download the zip package from [Releases](https://github.com/lxd1313/antigravity-splash/releases) into a permanent folder.
2. Double-click **`一键绑定桌面图标.cmd`** (or run `powershell -ExecutionPolicy Bypass -File .\shortcut-manager.ps1 -Action bind`):
   - Automatically backs up your existing Desktop `Antigravity.lnk` to `backup/Antigravity.desktop.original.lnk` (ignored by Git);
   - Rebinds your Desktop `Antigravity` shortcut to `AntigravityLauncher.exe` while keeping the original icon and name.
3. Double-click **`Antigravity`** on your Desktop as usual.
4. To revert at any time, run **`一键还原桌面图标.cmd`** (or `.\shortcut-manager.ps1 -Action restore`).

#### Standalone Preview
- Preview the native launcher window without opening the client:
  ```powershell
  .\AntigravityLauncher.exe --preview
  ```
- Open `index.html` directly in any modern browser and hover near the bottom to reveal live controls (play/pause, replay, speed, live text editing, `Apple / Google` theme toggle, fullscreen).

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
- `antigravityExe`: Target executable path (supports env vars like `%LOCALAPPDATA%`).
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
