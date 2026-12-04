using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace AntigravitySplash
{
    public class SplashConfig
    {
        public string text = "Welcome Antigravity";
        public string theme = "apple";
        // 播放倍速（默认 1.5x，实际时长约 7.5 秒；1.0 为原速 11.2 秒，可按需调至 1.2~2.0）
        public double speed = 1.5;
        // auto: 智能自适应匹配当前/上次 Antigravity 窗口大小、位置与最大化状态（默认）
        // fit: 按屏幕工作区比例舒适居中圆角大窗
        // workarea: 铺满任务栏上方工作区
        // custom: 严格使用 width x height 居中显示
        public string windowMode = "auto";
        public int width = 1360;
        public int height = 840;
        public bool launchAntigravity = true;
        public string antigravityExe = @"%LOCALAPPDATA%\Programs\Antigravity\Antigravity.exe";
        // 默认开启 CDP 随机端口，兼容 Obsidian Prism 等依赖调试端口的界面插件
        public string antigravityArgs = "--remote-debugging-port=0";
    }

    internal class AntigravityWindowState
    {
        public double x = 0;
        public double y = 0;
        public double width = 0;
        public double height = 0;
        public bool isMaximized = false;
        public bool isFullScreen = false;
    }

    public class SplashForm : Form
    {
        // Win32 DPI / DWM / 窗口控制 API
        [StructLayout(LayoutKind.Sequential)]
        private struct RECT
        {
            public int Left;
            public int Top;
            public int Right;
            public int Bottom;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct POINT
        {
            public int X;
            public int Y;
        }

        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [DllImport("user32.dll")]
        private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsIconic(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsZoomed(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        [DllImport("user32.dll")]
        private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

        [DllImport("shcore.dll")]
        private static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        [DllImport("dwmapi.dll")]
        private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT pvAttribute, int cbAttribute);

        [DllImport("user32.dll")]
        private static extern bool SetForegroundWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll")]
        private static extern bool ReleaseCapture();

        [DllImport("user32.dll")]
        private static extern IntPtr SendMessage(IntPtr hWnd, int msg, int wParam, int lParam);

        private const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
        private const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
        private const int DWMWA_WINDOW_CORNER_PREFERENCE = 33;
        private const int DWMWA_BORDER_COLOR = 34;
        private const int DWMWCP_DONOTROUND = 1;
        private const int DWMWCP_ROUND = 2;
        private const uint MONITOR_DEFAULTTONEAREST = 2;
        private const int MDT_EFFECTIVE_DPI = 0;
        private const int WM_NCLBUTTONDOWN = 0xA1;
        private const int HTCAPTION = 0x2;
        private const int SW_RESTORE = 9;
        private const int SW_SHOWNOACTIVATE = 4;
        private const uint SWP_NOSIZE = 0x0001;
        private const uint SWP_NOMOVE = 0x0002;
        private const uint SWP_NOACTIVATE = 0x0010;
        private const uint SWP_SHOWWINDOW = 0x0040;
        private const int CS_DROPSHADOW = 0x00020000;
        private static readonly IntPtr HWND_TOP = IntPtr.Zero;
        private static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);

        private readonly SplashConfig _config;
        private readonly string _appDir;
        private readonly bool _previewOnly;
        private readonly string _extraArgs;
        private readonly WebView2 _webView;
        private readonly System.Windows.Forms.Timer _fadeTimer;
        private readonly System.Windows.Forms.Timer _readyFallbackTimer;
        private readonly System.Windows.Forms.Timer _preloadWatchTimer;
        private readonly System.Windows.Forms.Timer _failsafeTimer;
        private readonly Stopwatch _fadeWatch = new Stopwatch();
        private readonly Stopwatch _revealWaitWatch = new Stopwatch();
        private readonly Stopwatch _targetFoundWatch = new Stopwatch();

        private bool _isEdgeToEdge = false;
        private bool _antigravityLaunched = false;
        private bool _hadWindowBeforeLaunch = false;
        private bool _targetWindowReady = false;
        private bool _waitingForTargetReveal = false;
        private bool _fadeInStarted = false;
        private bool _closingStarted = false;
        private bool _fadingIn = true;
        private bool _smoothRevealFade = false;
        private double _fadeDurationMs = 220.0;
        private double _fadeStartOpacity = 0.0;

        public SplashForm(SplashConfig config, string appDir, bool previewOnly, string extraArgs)
        {
            _config = config;
            _appDir = appDir;
            _previewOnly = previewOnly;
            _extraArgs = extraArgs ?? "";

            AutoScaleMode = AutoScaleMode.None;
            Text = "Antigravity";
            FormBorderStyle = FormBorderStyle.None;
            BackColor = Color.Black;
            StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = true;
            TopMost = true;
            DoubleBuffered = true;
            KeyPreview = true;
            Opacity = 0.0;

            try
            {
                string icoPath = Path.Combine(_appDir, "antigravity.ico");
                if (File.Exists(icoPath))
                {
                    Icon = new Icon(icoPath);
                }
                else
                {
                    Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
                }
            }
            catch
            {
                // 忽略图标加载失败
            }

            ApplyWindowBounds();

            _webView = new WebView2
            {
                Dock = DockStyle.Fill,
                DefaultBackgroundColor = Color.Black
            };
            Controls.Add(_webView);

            // 丝滑缓动窗体淡入/淡出计时器（~60fps，基于 Stopwatch 精确插值）
            _fadeTimer = new System.Windows.Forms.Timer { Interval = 15 };
            _fadeTimer.Tick += OnFadeTimerTick;

            // 首帧 ready 兜底计时器：优先等网页首帧渲染完毕秒开淡入，最多等 650ms 兜底防隐形
            _readyFallbackTimer = new System.Windows.Forms.Timer { Interval = 650 };
            _readyFallbackTimer.Tick += (s, e) =>
            {
                _readyFallbackTimer.Stop();
                StartFadeInIfNeeded();
            };

            // 后台预热与揭幕就绪监听：提前把新启动的 Antigravity 压在动画窗背后，揭幕前确认窗口已就绪
            _preloadWatchTimer = new System.Windows.Forms.Timer { Interval = 120 };
            _preloadWatchTimer.Tick += OnPreloadWatchTick;

            // 动态安全兜底，绝不卡死（按倍速自适应超时窗口，含最多 1.8s 冷启动就绪缓冲）
            double safeSpeed = (_config.speed >= 0.5 && _config.speed <= 3.0) ? _config.speed : 1.5;
            int failsafeMs = Math.Max(8500, (int)Math.Round(16500.0 / safeSpeed));
            _failsafeTimer = new System.Windows.Forms.Timer { Interval = failsafeMs };
            _failsafeTimer.Tick += (s, e) =>
            {
                _failsafeTimer.Stop();
                LaunchTargetAppIfNeeded();
                BeginFadeOutAndExit(false);
            };

            KeyDown += (s, e) =>
            {
                if (e.KeyCode == Keys.Escape || e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter)
                {
                    LaunchTargetAppIfNeeded();
                    BeginFadeOutAndExit(false);
                }
            };

            FormClosing += (s, e) =>
            {
                _fadeTimer.Stop();
                _readyFallbackTimer.Stop();
                _preloadWatchTimer.Stop();
                _failsafeTimer.Stop();
            };

            Load += OnFormLoad;
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                if (!_isEdgeToEdge)
                {
                    cp.ClassStyle |= CS_DROPSHADOW;
                }
                return cp;
            }
        }

        private void ApplyWindowBounds()
        {
            Rectangle wa = Screen.PrimaryScreen.WorkingArea;
            string mode = (_config.windowMode ?? "auto").Trim().ToLowerInvariant();
            _isEdgeToEdge = false;

            if (mode == "workarea")
            {
                _isEdgeToEdge = true;
                Bounds = wa;
                return;
            }

            if (mode == "auto")
            {
                Rectangle matchedBounds;
                bool matchedEdge;
                if (TryResolveAntigravityWindowBounds(out matchedBounds, out matchedEdge))
                {
                    _isEdgeToEdge = matchedEdge;
                    Bounds = matchedBounds;
                    return;
                }
            }

            int targetW;
            int targetH;

            if (mode == "custom")
            {
                double dpiScale = GetMonitorDpiScale(wa.Left + wa.Width / 2, wa.Top + wa.Height / 2);
                int scaledW = (int)Math.Round(_config.width * dpiScale);
                int scaledH = (int)Math.Round(_config.height * dpiScale);
                targetW = Math.Max(640, Math.Min(scaledW, wa.Width));
                targetH = Math.Max(420, Math.Min(scaledH, wa.Height));
            }
            else
            {
                // 兜底 fit 模式：按屏幕工作区比例舒适居中显示（保留桌面边距与任务栏）
                double dpiScale = GetMonitorDpiScale(wa.Left + wa.Width / 2, wa.Top + wa.Height / 2);
                int prefW = (int)Math.Round((_config.width > 400 ? _config.width : 1360) * dpiScale);
                int prefH = (int)Math.Round((_config.height > 300 ? _config.height : 840) * dpiScale);
                int fitW = (int)Math.Round(wa.Width * 0.80);
                int fitH = (int)Math.Round(wa.Height * 0.84);
                targetW = Math.Max(640, Math.Min(Math.Min(prefW, fitW), wa.Width - 64));
                targetH = Math.Max(420, Math.Min(Math.Min(prefH, fitH), wa.Height - 48));
            }

            int x = wa.Left + (wa.Width - targetW) / 2;
            int y = wa.Top + (wa.Height - targetH) / 2;
            Bounds = new Rectangle(x, y, targetW, targetH);
        }

        private bool TryResolveAntigravityWindowBounds(out Rectangle bounds, out bool isEdgeToEdge)
        {
            // 1. 优先匹配当前正在运行的可见 Antigravity 主窗口（所见即所得，直接贴合真实位置和尺寸）
            if (TryGetLiveAntigravityWindowBounds(out bounds, out isEdgeToEdge))
            {
                return true;
            }
            // 2. 冷启动时读取 Antigravity 保存的最新窗口状态 (%APPDATA%\Antigravity\window_state.json)
            if (TryReadSavedAntigravityWindowBounds(out bounds, out isEdgeToEdge))
            {
                return true;
            }
            bounds = Rectangle.Empty;
            isEdgeToEdge = false;
            return false;
        }

        private bool TryGetLiveAntigravityWindowBounds(out Rectangle bounds, out bool isEdgeToEdge)
        {
            bounds = Rectangle.Empty;
            isEdgeToEdge = false;
            try
            {
                var pids = new HashSet<uint>();
                foreach (var p in Process.GetProcessesByName("Antigravity"))
                {
                    pids.Add((uint)p.Id);
                }
                if (pids.Count == 0) return false;

                IntPtr bestHwnd = IntPtr.Zero;
                long bestArea = 0;

                EnumWindows(delegate(IntPtr hWnd, IntPtr lParam)
                {
                    if (!IsWindowVisible(hWnd) || IsIconic(hWnd)) return true;
                    uint wpid;
                    GetWindowThreadProcessId(hWnd, out wpid);
                    if (!pids.Contains(wpid)) return true;

                    RECT r;
                    if (!GetVisibleWindowRect(hWnd, out r)) return true;
                    int w = r.Right - r.Left;
                    int h = r.Bottom - r.Top;
                    if (w < 320 || h < 240) return true;

                    long area = (long)w * h;
                    if (area > bestArea)
                    {
                        bestArea = area;
                        bestHwnd = hWnd;
                    }
                    return true;
                }, IntPtr.Zero);

                if (bestHwnd == IntPtr.Zero) return false;

                RECT bestRect;
                if (!GetVisibleWindowRect(bestHwnd, out bestRect)) return false;

                Rectangle rawRect = Rectangle.FromLTRB(bestRect.Left, bestRect.Top, bestRect.Right, bestRect.Bottom);
                Screen scr = Screen.FromHandle(bestHwnd);

                if (IsZoomed(bestHwnd))
                {
                    bounds = scr.WorkingArea;
                    isEdgeToEdge = true;
                    return true;
                }

                // 若该窗口几乎完全贴合屏幕或工作区，视为无圆角贴边
                bool fullBounds = Math.Abs(rawRect.Width - scr.Bounds.Width) <= 8 &&
                                  Math.Abs(rawRect.Height - scr.Bounds.Height) <= 8;
                bool fullWork = Math.Abs(rawRect.Width - scr.WorkingArea.Width) <= 8 &&
                                Math.Abs(rawRect.Height - scr.WorkingArea.Height) <= 8;
                isEdgeToEdge = fullBounds || fullWork;
                bounds = ClampToScreenIfOffscreen(rawRect, scr);
                return true;
            }
            catch
            {
                return false;
            }
        }

        private static bool GetVisibleWindowRect(IntPtr hWnd, out RECT rect)
        {
            rect = new RECT();
            try
            {
                int hr = DwmGetWindowAttribute(hWnd, DWMWA_EXTENDED_FRAME_BOUNDS, out rect, Marshal.SizeOf(typeof(RECT)));
                if (hr == 0 && (rect.Right - rect.Left) > 0 && (rect.Bottom - rect.Top) > 0)
                {
                    return true;
                }
            }
            catch
            {
                // DWM 不可用时平滑回退 GetWindowRect
            }
            return GetWindowRect(hWnd, out rect);
        }

        private bool TryReadSavedAntigravityWindowBounds(out Rectangle bounds, out bool isEdgeToEdge)
        {
            bounds = Rectangle.Empty;
            isEdgeToEdge = false;
            try
            {
                string statePath = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                    "Antigravity",
                    "window_state.json"
                );
                if (!File.Exists(statePath)) return false;

                string json = File.ReadAllText(statePath, Encoding.UTF8);
                var ser = new JavaScriptSerializer();
                var state = ser.Deserialize<AntigravityWindowState>(json);
                if (state == null) return false;

                // Electron 写入的 window_state.json 坐标与宽高均为 DIP（96 DPI 基准逻辑像素）
                double primaryScale = GetMonitorDpiScale(
                    Screen.PrimaryScreen.Bounds.Left + Screen.PrimaryScreen.Bounds.Width / 2,
                    Screen.PrimaryScreen.Bounds.Top + Screen.PrimaryScreen.Bounds.Height / 2
                );

                int estCenterX = (int)Math.Round((state.x + Math.Max(state.width, 400) * 0.5) * primaryScale);
                int estCenterY = (int)Math.Round((state.y + Math.Max(state.height, 300) * 0.5) * primaryScale);
                Screen targetScreen = Screen.FromPoint(new Point(estCenterX, estCenterY));

                if (state.isFullScreen)
                {
                    bounds = targetScreen.Bounds;
                    isEdgeToEdge = true;
                    return true;
                }

                if (state.isMaximized)
                {
                    bounds = targetScreen.WorkingArea;
                    isEdgeToEdge = true;
                    return true;
                }

                if (state.width < 320 || state.height < 240) return false;

                double monitorScale = GetMonitorDpiScale(
                    targetScreen.Bounds.Left + targetScreen.Bounds.Width / 2,
                    targetScreen.Bounds.Top + targetScreen.Bounds.Height / 2
                );

                int physX = (int)Math.Round(state.x * monitorScale);
                int physY = (int)Math.Round(state.y * monitorScale);
                int physW = (int)Math.Round(state.width * monitorScale);
                int physH = (int)Math.Round(state.height * monitorScale);

                Rectangle candidate = new Rectangle(physX, physY, physW, physH);
                bounds = ClampToScreenIfOffscreen(candidate, targetScreen);

                Rectangle wa = targetScreen.WorkingArea;
                isEdgeToEdge = (Math.Abs(bounds.Width - wa.Width) <= 8 && Math.Abs(bounds.Height - wa.Height) <= 8);
                return true;
            }
            catch
            {
                return false;
            }
        }

        private static Rectangle ClampToScreenIfOffscreen(Rectangle rect, Screen scr)
        {
            Rectangle wa = scr.WorkingArea;
            int w = Math.Max(480, Math.Min(rect.Width, scr.Bounds.Width));
            int h = Math.Max(320, Math.Min(rect.Height, scr.Bounds.Height));
            int x = rect.Left;
            int y = rect.Top;

            // 若记录位置已经飘出当前可见桌面（例如拔掉了外接副屏），安全拉回可见区域
            Rectangle inter = Rectangle.Intersect(new Rectangle(x, y, w, h), wa);
            if (inter.Width < Math.Min(w, 200) || inter.Height < Math.Min(h, 150))
            {
                w = Math.Min(w, wa.Width);
                h = Math.Min(h, wa.Height);
                x = wa.Left + (wa.Width - w) / 2;
                y = wa.Top + (wa.Height - h) / 2;
            }
            return new Rectangle(x, y, w, h);
        }

        private static double GetMonitorDpiScale(int physX, int physY)
        {
            try
            {
                POINT pt = new POINT { X = physX, Y = physY };
                IntPtr hMon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
                if (hMon != IntPtr.Zero)
                {
                    uint dpiX;
                    uint dpiY;
                    if (GetDpiForMonitor(hMon, MDT_EFFECTIVE_DPI, out dpiX, out dpiY) == 0 && dpiX >= 96)
                    {
                        return dpiX / 96.0;
                    }
                }
            }
            catch
            {
                // 旧版 Windows 回退到 Graphics DPI
            }
            try
            {
                using (var g = Graphics.FromHwnd(IntPtr.Zero))
                {
                    if (g.DpiX >= 96.0f) return g.DpiX / 96.0;
                }
            }
            catch
            {
            }
            return 1.0;
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            ApplyWin11FrameEffects();
        }

        private void ApplyWin11FrameEffects()
        {
            try
            {
                int dark = 1;
                DwmSetWindowAttribute(Handle, DWMWA_USE_IMMERSIVE_DARK_MODE, ref dark, sizeof(int));

                // 贴边（最大化/全屏/铺满工作区）时禁用圆角，窗口模式启用 Win11 原生圆角 + 暗色 1px 细腻描边
                if (_isEdgeToEdge)
                {
                    int noRound = DWMWCP_DONOTROUND;
                    DwmSetWindowAttribute(Handle, DWMWA_WINDOW_CORNER_PREFERENCE, ref noRound, sizeof(int));
                }
                else
                {
                    int round = DWMWCP_ROUND;
                    DwmSetWindowAttribute(Handle, DWMWA_WINDOW_CORNER_PREFERENCE, ref round, sizeof(int));

                    // BGR 格式深灰微边 #28282D，还原 Antigravity 暗色客户端边框质感
                    int borderColor = 0x002D2828;
                    DwmSetWindowAttribute(Handle, DWMWA_BORDER_COLOR, ref borderColor, sizeof(int));
                }
            }
            catch
            {
                // Win10 上平滑降级，不影响运行
            }
        }

        private async void OnFormLoad(object sender, EventArgs e)
        {
            _hadWindowBeforeLaunch = (FindAntigravityMainWindow() != IntPtr.Zero);
            _targetWindowReady = _hadWindowBeforeLaunch;
            // 等待网页首帧 ready 信号再淡入，避免先干等黑屏；650ms 兜底防 WebView2 过慢
            _readyFallbackTimer.Start();
            _failsafeTimer.Start();

            try
            {
                string userDataDir = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "AntigravitySplash",
                    "WebView2Data"
                );
                Directory.CreateDirectory(userDataDir);

                var env = await CoreWebView2Environment.CreateAsync(null, userDataDir);
                await _webView.EnsureCoreWebView2Async(env);

                var core = _webView.CoreWebView2;
                var settings = core.Settings;
                settings.AreDefaultContextMenusEnabled = false;
                settings.AreDevToolsEnabled = false;
                settings.AreBrowserAcceleratorKeysEnabled = false;
                settings.IsStatusBarEnabled = false;
                settings.IsZoomControlEnabled = false;
                settings.IsBuiltInErrorPageEnabled = false;

                // 将本地目录映射为虚拟本地主机，零外网依赖、支持完整现代 Web 能力
                core.SetVirtualHostNameToFolderMapping(
                    "splash.local",
                    _appDir,
                    CoreWebView2HostResourceAccessKind.Allow
                );

                core.WebMessageReceived += OnWebMessageReceived;

                string textParam = Uri.EscapeDataString(_config.text ?? "Welcome Antigravity");
                string themeParam = Uri.EscapeDataString(_config.theme ?? "apple");
                double speedVal = (_config.speed >= 0.5 && _config.speed <= 3.0) ? _config.speed : 1.5;
                string speedParam = speedVal.ToString(System.Globalization.CultureInfo.InvariantCulture);
                string url = string.Format("https://splash.local/index.html?mode=launcher&text={0}&theme={1}&speed={2}", textParam, themeParam, speedParam);
                core.Navigate(url);
            }
            catch
            {
                // 若 WebView2 初始化异常，直接兜底启动 Antigravity 防止阻断用户使用
                LaunchTargetAppIfNeeded();
                BeginFadeOutAndExit();
            }
        }

        private void OnWebMessageReceived(object sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            string msg = "";
            try
            {
                msg = e.TryGetWebMessageAsString();
            }
            catch
            {
                return;
            }

            if (msg == "ready")
            {
                _readyFallbackTimer.Stop();
                StartFadeInIfNeeded();
            }
            else if (msg == "launch")
            {
                LaunchTargetAppIfNeeded();
            }
            else if (msg == "reveal")
            {
                // 最后一道光框冲出窗外瞬间：确认底层客户端就绪后柔和缓动淡出，自然揭开工作台
                LaunchTargetAppIfNeeded();
                RequestSmoothReveal();
            }
            else if (msg == "done")
            {
                LaunchTargetAppIfNeeded();
                if (_waitingForTargetReveal)
                {
                    // 正在短暂等待冷启动客户端窗口出现时，交由 _preloadWatchTimer 最多等待 1.8s 后优雅揭幕
                    return;
                }
                BeginFadeOutAndExit(true);
            }
            else if (msg == "drag")
            {
                if (!_isEdgeToEdge)
                {
                    ReleaseCapture();
                    SendMessage(Handle, WM_NCLBUTTONDOWN, HTCAPTION, 0);
                }
            }
        }

        private void LaunchTargetAppIfNeeded()
        {
            if (_antigravityLaunched || _previewOnly || !_config.launchAntigravity) return;
            _antigravityLaunched = true;

            try
            {
                string rawPath = _config.antigravityExe;
                if (string.IsNullOrWhiteSpace(rawPath))
                {
                    rawPath = @"%LOCALAPPDATA%\Programs\Antigravity\Antigravity.exe";
                }
                string exePath = Environment.ExpandEnvironmentVariables(rawPath);
                if (File.Exists(exePath))
                {
                    string mergedArgs = BuildLaunchArguments(_config.antigravityArgs, _extraArgs);
                    var psi = new ProcessStartInfo
                    {
                        FileName = exePath,
                        Arguments = mergedArgs,
                        WorkingDirectory = Path.GetDirectoryName(exePath),
                        UseShellExecute = true
                    };
                    Process.Start(psi);
                    _preloadWatchTimer.Start();
                }
            }
            catch
            {
                // 静默忽略启动异常，保证动画窗正常退出
            }
        }

        private void StartFadeInIfNeeded()
        {
            if (_fadeInStarted || _closingStarted) return;
            _fadeInStarted = true;
            _fadingIn = true;
            _fadeStartOpacity = Opacity;
            _fadeDurationMs = 220.0;
            _fadeWatch.Restart();
            _fadeTimer.Start();
        }

        private void RequestSmoothReveal()
        {
            if (_closingStarted) return;
            if (_previewOnly || !_config.launchAntigravity)
            {
                BeginFadeOutAndExit(true);
                return;
            }

            IntPtr agHwnd = FindAntigravityMainWindow();
            if (agHwnd != IntPtr.Zero)
            {
                _targetWindowReady = true;
                BeginFadeOutAndExit(true);
                return;
            }

            // 冷启动较慢时最多轻量等待 1.8 秒，待客户端主窗冒头并稳定首帧后再揭幕，彻底避免先露桌面再弹窗
            if (!_waitingForTargetReveal)
            {
                _waitingForTargetReveal = true;
                _revealWaitWatch.Restart();
                _targetFoundWatch.Reset();
                _preloadWatchTimer.Start();
            }
        }

        private void OnPreloadWatchTick(object sender, EventArgs e)
        {
            if (_closingStarted)
            {
                _preloadWatchTimer.Stop();
                return;
            }

            IntPtr agHwnd = FindAntigravityMainWindow();
            if (agHwnd != IntPtr.Zero)
            {
                if (!_targetWindowReady)
                {
                    _targetWindowReady = true;
                    _targetFoundWatch.Restart();
                    // 确保客户端仅停留在普通窗口层（TopMost 动画窗天然在其上方，切忌插到 Handle 后面以免被升级为永久置顶）
                    try
                    {
                        PlaceWindowInNormalBand(agHwnd, false, false);
                    }
                    catch
                    {
                    }
                }

                if (_waitingForTargetReveal)
                {
                    // 新窗口刚冒头时给 160ms 让 Electron 首帧稳定，随后柔和揭幕
                    if (_hadWindowBeforeLaunch || !_targetFoundWatch.IsRunning || _targetFoundWatch.ElapsedMilliseconds >= 160)
                    {
                        _waitingForTargetReveal = false;
                        _preloadWatchTimer.Stop();
                        BeginFadeOutAndExit(true);
                    }
                }
            }
            else if (_waitingForTargetReveal && _revealWaitWatch.ElapsedMilliseconds >= 1800)
            {
                // 超时 1.8s 兜底淡出，绝不卡住用户
                _waitingForTargetReveal = false;
                _preloadWatchTimer.Stop();
                BeginFadeOutAndExit(true);
            }
        }

        private static string BuildLaunchArguments(string configArgs, string extraArgs)
        {
            string cfg = (configArgs ?? "").Trim();
            string extra = (extraArgs ?? "").Trim();
            if (string.IsNullOrEmpty(cfg)) return extra;
            if (string.IsNullOrEmpty(extra)) return cfg;
            // 若外部透传参数已包含 --remote-debugging-port，且配置仅是该默认开关，则不重复叠加
            if (extra.IndexOf("--remote-debugging-port", StringComparison.OrdinalIgnoreCase) >= 0 &&
                string.Equals(cfg, "--remote-debugging-port=0", StringComparison.OrdinalIgnoreCase))
            {
                return extra;
            }
            return cfg + " " + extra;
        }

        private IntPtr FindAntigravityMainWindow()
        {
            IntPtr found = IntPtr.Zero;
            try
            {
                var pids = new HashSet<uint>();
                foreach (var p in Process.GetProcessesByName("Antigravity"))
                {
                    if (p.MainWindowHandle != IntPtr.Zero)
                    {
                        return p.MainWindowHandle;
                    }
                    pids.Add((uint)p.Id);
                }
                if (pids.Count == 0) return IntPtr.Zero;

                long bestArea = 0;
                EnumWindows(delegate(IntPtr hWnd, IntPtr lParam)
                {
                    if (!IsWindowVisible(hWnd)) return true;
                    uint wpid;
                    GetWindowThreadProcessId(hWnd, out wpid);
                    if (!pids.Contains(wpid)) return true;
                    RECT r;
                    if (!GetVisibleWindowRect(hWnd, out r)) return true;
                    long area = (long)(r.Right - r.Left) * (r.Bottom - r.Top);
                    if (area > bestArea)
                    {
                        bestArea = area;
                        found = hWnd;
                    }
                    return true;
                }, IntPtr.Zero);
            }
            catch
            {
            }
            return found;
        }

        private static void PlaceWindowInNormalBand(IntPtr hwnd, bool bringToNormalTop, bool showWindow)
        {
            if (hwnd == IntPtr.Zero) return;
            // 绝不传 TopMost 的 SplashForm Handle 作为 SetWindowPos 的 hWndInsertAfter，
            // 否则在存在任务栏等其他 TopMost 窗口时，Windows 会将普通客户端传染升级为 WS_EX_TOPMOST 导致永久置顶。
            SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            if (bringToNormalTop || showWindow)
            {
                uint flags = SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE;
                if (showWindow) flags |= SWP_SHOWWINDOW;
                SetWindowPos(hwnd, HWND_TOP, 0, 0, 0, 0, flags);
            }
        }

        private void PrepareAntigravityBehindSplash()
        {
            if (_previewOnly || !_config.launchAntigravity) return;
            try
            {
                IntPtr agHwnd = FindAntigravityMainWindow();
                if (agHwnd != IntPtr.Zero)
                {
                    if (IsIconic(agHwnd))
                    {
                        ShowWindowAsync(agHwnd, SW_RESTORE);
                    }
                    else
                    {
                        ShowWindowAsync(agHwnd, SW_SHOWNOACTIVATE);
                    }
                    // 将已就绪的 Antigravity 主窗口置于普通窗口层最前（位于 TopMost 动画窗正后方，且不进入置顶层）
                    PlaceWindowInNormalBand(agHwnd, true, true);
                }
            }
            catch
            {
            }
        }

        private void BringAntigravityToFront()
        {
            if (_previewOnly || !_config.launchAntigravity) return;
            try
            {
                IntPtr agHwnd = FindAntigravityMainWindow();
                if (agHwnd != IntPtr.Zero)
                {
                    if (IsIconic(agHwnd))
                    {
                        ShowWindowAsync(agHwnd, SW_RESTORE);
                    }
                    PlaceWindowInNormalBand(agHwnd, false, false);
                    SetForegroundWindow(agHwnd);
                }
            }
            catch
            {
                // 忽略前景激活权限限制
            }
        }

        private void BeginFadeOutAndExit()
        {
            BeginFadeOutAndExit(false);
        }

        private void BeginFadeOutAndExit(bool smoothReveal)
        {
            if (_closingStarted) return;
            _closingStarted = true;
            _waitingForTargetReveal = false;
            _fadingIn = false;
            _smoothRevealFade = smoothReveal;
            _readyFallbackTimer.Stop();
            _preloadWatchTimer.Stop();
            _failsafeTimer.Stop();

            _fadeStartOpacity = Opacity;
            if (smoothReveal)
            {
                // 穿屏揭幕模式：保持动画窗顶层，用 380ms 余弦缓动柔和渐隐，让已就绪的客户端在光门后自然浮现
                _fadeDurationMs = 380.0;
                PrepareAntigravityBehindSplash();
            }
            else
            {
                // 快捷跳过/兜底模式：140ms 利落缓出并切进客户端
                _fadeDurationMs = 140.0;
                TopMost = false;
                BringAntigravityToFront();
            }
            _fadeWatch.Restart();
            _fadeTimer.Start();
        }

        private void OnFadeTimerTick(object sender, EventArgs e)
        {
            double p = Math.Min(1.0, Math.Max(0.0, _fadeWatch.Elapsed.TotalMilliseconds / Math.Max(_fadeDurationMs, 1.0)));

            if (_fadingIn)
            {
                // easeOutCubic：轻快通透的 Apple 级淡入
                double eased = 1.0 - Math.Pow(1.0 - p, 3.0);
                double next = _fadeStartOpacity + (1.0 - _fadeStartOpacity) * eased;
                if (p >= 1.0 || next >= 0.995)
                {
                    Opacity = 1.0;
                    _fadeTimer.Stop();
                }
                else
                {
                    Opacity = next;
                }
            }
            else
            {
                // 揭幕用 easeInOutSine 极柔缓出；快捷键跳过用 easeOutQuad 利落退出
                double eased = _smoothRevealFade
                    ? 0.5 * (1.0 - Math.Cos(Math.PI * p))
                    : (1.0 - (1.0 - p) * (1.0 - p));
                double next = _fadeStartOpacity * (1.0 - eased);
                if (p >= 1.0 || next <= 0.005)
                {
                    Opacity = 0.0;
                    _fadeTimer.Stop();
                    TopMost = false;
                    BringAntigravityToFront();
                    Close();
                }
                else
                {
                    Opacity = next;
                }
            }
        }

        public static void EnableHighDpi()
        {
            try
            {
                // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
                if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
                {
                    SetProcessDPIAware();
                }
            }
            catch
            {
                try { SetProcessDPIAware(); } catch { }
            }
        }
    }

    internal static class Program
    {
        [STAThread]
        private static void Main(string[] args)
        {
            SplashForm.EnableHighDpi();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            string appDir = AppDomain.CurrentDomain.BaseDirectory;
            bool previewOnly = false;
            var passthrough = new List<string>();
            foreach (string a in args)
            {
                if (string.Equals(a, "--preview", StringComparison.OrdinalIgnoreCase))
                {
                    previewOnly = true;
                }
                else if (!string.IsNullOrWhiteSpace(a))
                {
                    passthrough.Add(QuoteArgIfNeeded(a));
                }
            }
            string extraArgs = string.Join(" ", passthrough.ToArray());

            // 正式启动模式开启单实例互斥锁，防止双击手抖连开叠出多个启动动画窗
            Mutex singleInstanceMutex = null;
            if (!previewOnly)
            {
                bool createdNew;
                singleInstanceMutex = new Mutex(true, @"Local\AntigravitySplashLauncher_SingleInstance", out createdNew);
                if (!createdNew)
                {
                    singleInstanceMutex.Dispose();
                    return;
                }
            }

            try
            {
                SplashConfig cfg = LoadConfig(Path.Combine(appDir, "config.json"));
                using (var form = new SplashForm(cfg, appDir, previewOnly, extraArgs))
                {
                    Application.Run(form);
                }
            }
            finally
            {
                if (singleInstanceMutex != null)
                {
                    try { singleInstanceMutex.ReleaseMutex(); } catch { }
                    singleInstanceMutex.Dispose();
                }
            }
        }

        private static string QuoteArgIfNeeded(string arg)
        {
            if (string.IsNullOrEmpty(arg)) return "\"\"";
            if (arg.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return arg;
            return "\"" + arg.Replace("\"", "\\\"") + "\"";
        }

        private static SplashConfig LoadConfig(string path)
        {
            var cfg = new SplashConfig();
            if (!File.Exists(path)) return cfg;

            try
            {
                string json = File.ReadAllText(path, Encoding.UTF8);
                var ser = new JavaScriptSerializer();
                var parsed = ser.Deserialize<SplashConfig>(json);
                if (parsed != null) return parsed;
            }
            catch
            {
                // 配置解析失败时安全回退默认值
            }
            return cfg;
        }
    }
}
