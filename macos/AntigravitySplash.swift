import AppKit
import CoreGraphics
import Darwin
import Foundation
import WebKit

struct SplashConfig: Codable {
    var text: String?
    var theme: String?
    var speed: Double?
    var windowMode: String?
    var width: Int?
    var height: Int?
    var launchAntigravity: Bool?
    var antigravityExe: String?
    var antigravityMac: String?
    var antigravityArgs: String?

    static func `default`() -> SplashConfig {
        return SplashConfig(
            text: "Welcome Antigravity",
            theme: "apple",
            speed: 1.5,
            windowMode: "auto",
            width: 1360,
            height: 840,
            launchAntigravity: true,
            antigravityExe: nil,
            antigravityMac: "/Applications/Antigravity.app",
            antigravityArgs: "--remote-debugging-port=0"
        )
    }
}

struct AntigravityWindowState: Codable {
    var x: Double?
    var y: Double?
    var width: Double?
    var height: Double?
    var isMaximized: Bool?
    var isFullScreen: Bool?
}

final class SplashWindow: NSWindow {
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return true }
}

final class SplashWebView: WKWebView {
    var allowWindowDrag: Bool = true
    var onDoubleClick: (() -> Void)?

    override var mouseDownCanMoveWindow: Bool {
        return allowWindowDrag
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount >= 2 {
            onDoubleClick?()
            return
        }
        super.mouseDown(with: event)
    }
}

final class SplashAppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private let config: SplashConfig
    private let resourceRoot: URL
    private let indexHtmlURL: URL
    private let previewOnly: Bool
    private let extraArgs: [String]

    private var window: SplashWindow!
    private var webView: SplashWebView!
    private var isEdgeToEdge: Bool = false

    private var fadeInStarted = false
    private var closingStarted = false
    private var antigravityLaunched = false
    private var hadWindowBeforeLaunch = false
    private var targetWindowReady = false
    private var waitingForTargetReveal = false
    private var targetFoundDate: Date?
    private var revealWaitStartDate: Date?
    private var launchedAppPID: pid_t?

    private var readyFallbackTimer: Timer?
    private var preloadWatchTimer: Timer?
    private var failsafeTimer: Timer?
    private var keyMonitor: Any?

    init(
        config: SplashConfig,
        resourceRoot: URL,
        indexHtmlURL: URL,
        previewOnly: Bool,
        extraArgs: [String]
    ) {
        self.config = config
        self.resourceRoot = resourceRoot
        self.indexHtmlURL = indexHtmlURL
        self.previewOnly = previewOnly
        self.extraArgs = extraArgs
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let (frame, edgeToEdge) = computeInitialFrame()
        self.isEdgeToEdge = edgeToEdge

        let win = SplashWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.backgroundColor = .clear
        win.isOpaque = false
        win.hasShadow = true
        win.level = .floating
        win.collectionBehavior = [.moveToActiveSpace]
        win.alphaValue = 0.0
        win.isReleasedWhenClosed = false
        win.isMovableByWindowBackground = !edgeToEdge

        let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
        container.autoresizingMask = [.width, .height]
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.cgColor
        container.layer?.cornerRadius = edgeToEdge ? 0.0 : 14.0
        container.layer?.masksToBounds = true
        win.contentView = container

        let webConfig = WKWebViewConfiguration()
        let contentController = WKUserContentController()
        contentController.add(self, name: "splash")

        let disableContextMenuScript = WKUserScript(
            source: "window.addEventListener('contextmenu', function(e){ e.preventDefault(); }, true);",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        contentController.addUserScript(disableContextMenuScript)
        webConfig.userContentController = contentController

        let wv = SplashWebView(frame: container.bounds, configuration: webConfig)
        wv.autoresizingMask = [.width, .height]
        wv.allowWindowDrag = !edgeToEdge
        wv.onDoubleClick = { [weak self] in
            self?.skipSplashImmediately()
        }
        wv.setValue(false, forKey: "drawsBackground")
        wv.navigationDelegate = self
        container.addSubview(wv)

        self.window = win
        self.webView = wv

        hadWindowBeforeLaunch = (findLiveAntigravityWindow() != nil)
        targetWindowReady = hadWindowBeforeLaunch

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == 53 || event.keyCode == 49 || event.keyCode == 36 || event.keyCode == 76 {
                self.skipSplashImmediately()
                return nil
            }
            return event
        }

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        readyFallbackTimer = Timer.scheduledTimer(withTimeInterval: 0.65, repeats: false) { [weak self] _ in
            self?.startFadeInIfNeeded()
        }
        failsafeTimer = Timer.scheduledTimer(withTimeInterval: 16.0, repeats: false) { [weak self] _ in
            self?.launchTargetAppIfNeeded()
            self?.beginFadeOutAndExit(bringToFront: true, fast: false)
        }

        loadSplashPage()
    }

    func applicationWillTerminate(_ notification: Notification) {
        readyFallbackTimer?.invalidate()
        preloadWatchTimer?.invalidate()
        failsafeTimer?.invalidate()
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    private func loadSplashPage() {
        var components = URLComponents(url: indexHtmlURL, resolvingAgainstBaseURL: false)
        let textVal = (config.text?.isEmpty == false) ? config.text! : "Welcome Antigravity"
        let themeVal = (config.theme == "google") ? "google" : "apple"
        let rawSpeed = config.speed ?? 1.5
        let speedVal = (rawSpeed >= 0.5 && rawSpeed <= 3.0) ? rawSpeed : 1.5

        components?.queryItems = [
            URLQueryItem(name: "mode", value: "launcher"),
            URLQueryItem(name: "text", value: textVal),
            URLQueryItem(name: "theme", value: themeVal),
            URLQueryItem(name: "speed", value: String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), speedVal))
        ]

        if let targetURL = components?.url {
            webView.loadFileURL(targetURL, allowingReadAccessTo: resourceRoot)
        } else {
            webView.loadFileURL(indexHtmlURL, allowingReadAccessTo: resourceRoot)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        launchTargetAppIfNeeded()
        beginFadeOutAndExit(bringToFront: true, fast: true)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        launchTargetAppIfNeeded()
        beginFadeOutAndExit(bringToFront: true, fast: true)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String else { return }
        switch body {
        case "ready":
            readyFallbackTimer?.invalidate()
            startFadeInIfNeeded()
        case "launch":
            launchTargetAppIfNeeded()
        case "reveal":
            launchTargetAppIfNeeded()
            requestSmoothReveal()
        case "done":
            launchTargetAppIfNeeded()
            if waitingForTargetReveal {
                return
            }
            beginFadeOutAndExit(bringToFront: true, fast: false)
        case "drag":
            if !isEdgeToEdge, let event = NSApp.currentEvent {
                if event.type == .leftMouseDown || event.type == .leftMouseDragged {
                    window.performDrag(with: event)
                }
            }
        default:
            break
        }
    }

    private func skipSplashImmediately() {
        launchTargetAppIfNeeded()
        beginFadeOutAndExit(bringToFront: true, fast: true)
    }

    private func startFadeInIfNeeded() {
        if fadeInStarted || closingStarted { return }
        fadeInStarted = true
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1.0
        }
    }

    private func requestSmoothReveal() {
        if closingStarted { return }
        if previewOnly || config.launchAntigravity == false {
            beginFadeOutAndExit(bringToFront: true, fast: false)
            return
        }

        if findLiveAntigravityWindow() != nil {
            targetWindowReady = true
            beginFadeOutAndExit(bringToFront: true, fast: false)
            return
        }

        if !waitingForTargetReveal {
            waitingForTargetReveal = true
            revealWaitStartDate = Date()
            if preloadWatchTimer == nil {
                startPreloadWatchTimer()
            }
        }
    }

    private func startPreloadWatchTimer() {
        preloadWatchTimer?.invalidate()
        preloadWatchTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            self?.onPreloadWatchTick()
        }
    }

    private func onPreloadWatchTick() {
        if closingStarted {
            preloadWatchTimer?.invalidate()
            return
        }

        if !targetWindowReady {
            if findLiveAntigravityWindow() != nil {
                targetWindowReady = true
                targetFoundDate = Date()
            }
        }

        if waitingForTargetReveal {
            let elapsedWait = Date().timeIntervalSince(revealWaitStartDate ?? Date())
            if targetWindowReady {
                let settleElapsed = Date().timeIntervalSince(targetFoundDate ?? Date())
                if hadWindowBeforeLaunch || settleElapsed >= 0.16 {
                    preloadWatchTimer?.invalidate()
                    beginFadeOutAndExit(bringToFront: true, fast: false)
                    return
                }
            } else if elapsedWait >= 1.8 {
                preloadWatchTimer?.invalidate()
                beginFadeOutAndExit(bringToFront: true, fast: false)
            }
        }
    }

    private func beginFadeOutAndExit(bringToFront: Bool, fast: Bool) {
        if closingStarted { return }
        closingStarted = true
        readyFallbackTimer?.invalidate()
        preloadWatchTimer?.invalidate()
        failsafeTimer?.invalidate()

        if bringToFront && !previewOnly && config.launchAntigravity != false {
            activateTargetAntigravity()
        }

        window.level = .normal
        let duration = fast ? 0.14 : 0.38
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: fast ? .easeOut : .easeInEaseOut)
            window.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.window.orderOut(nil)
            NSApp.terminate(nil)
        })
    }

    private func launchTargetAppIfNeeded() {
        if antigravityLaunched || previewOnly || config.launchAntigravity == false { return }
        antigravityLaunched = true

        guard let targetURL = resolveTargetAppURL() else { return }
        let launchArgs = buildLaunchArguments(configArgs: config.antigravityArgs, extraArgs: extraArgs)

        if targetURL.pathExtension.lowercased() == "app" {
            let openConfig = NSWorkspace.OpenConfiguration()
            openConfig.arguments = launchArgs
            openConfig.activates = false
            openConfig.addsToRecentItems = false
            NSWorkspace.shared.openApplication(at: targetURL, configuration: openConfig) { [weak self] app, _ in
                if let pid = app?.processIdentifier {
                    DispatchQueue.main.async {
                        self?.launchedAppPID = pid
                    }
                }
            }
        } else {
            let proc = Process()
            proc.executableURL = targetURL
            proc.arguments = launchArgs
            proc.currentDirectoryURL = targetURL.deletingLastPathComponent()
            do {
                try proc.run()
                launchedAppPID = proc.processIdentifier
            } catch {
                return
            }
        }

        startPreloadWatchTimer()
    }

    private func activateTargetAntigravity() {
        let running = NSWorkspace.shared.runningApplications
        if let pid = launchedAppPID,
           let matched = running.first(where: { $0.processIdentifier == pid }) {
            matched.activate(options: [.activateIgnoringOtherApps])
            return
        }

        let myPID = ProcessInfo.processInfo.processIdentifier
        for app in running {
            if app.processIdentifier == myPID { continue }
            let name = (app.localizedName ?? "").lowercased()
            let execName = (app.executableURL?.lastPathComponent ?? "").lowercased()
            if name == "antigravity" || execName == "antigravity" {
                app.activate(options: [.activateIgnoringOtherApps])
                return
            }
        }
    }

    private func resolveTargetAppURL() -> URL? {
        var candidates: [String] = []
        if let macPath = config.antigravityMac, !macPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            candidates.append(expandUserPath(macPath))
        }
        if let exePath = config.antigravityExe, !exePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lower = exePath.lowercased()
            if !lower.contains(".exe") && !lower.contains("%") {
                candidates.append(expandUserPath(exePath))
            }
        }
        candidates.append("/Applications/Antigravity.app")
        candidates.append((NSHomeDirectory() as NSString).appendingPathComponent("Applications/Antigravity.app"))
        candidates.append("/Applications/Antigravity IDE.app")

        let fm = FileManager.default
        for path in candidates {
            if fm.fileExists(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }
        return nil
    }

    private func computeInitialFrame() -> (NSRect, Bool) {
        let mode = (config.windowMode ?? "auto").lowercased()
        if mode == "auto", let resolved = resolveAntigravityWindowBounds() {
            return resolved
        }

        let targetScreen = activeMouseScreen() ?? NSScreen.main ?? NSScreen.screens.first
        let vis = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1360, height: 840)

        if mode == "workarea" {
            return (vis, true)
        }

        if mode == "custom" {
            let w = CGFloat(max(640, config.width ?? 1360))
            let h = CGFloat(max(420, config.height ?? 840))
            let clampedW = min(w, vis.width)
            let clampedH = min(h, vis.height)
            let x = vis.minX + floor((vis.width - clampedW) / 2.0)
            let y = vis.minY + floor((vis.height - clampedH) / 2.0)
            return (NSRect(x: x, y: y, width: clampedW, height: clampedH), false)
        }

        var fitW = min(max(floor(vis.width * 0.78), 860), vis.width - 48)
        var fitH = floor(fitW * 10.0 / 16.0)
        if fitH > vis.height - 48 {
            fitH = vis.height - 48
            fitW = floor(fitH * 16.0 / 10.0)
        }
        fitW = min(max(fitW, 640), vis.width)
        fitH = min(max(fitH, 420), vis.height)
        let x = vis.minX + floor((vis.width - fitW) / 2.0)
        let y = vis.minY + floor((vis.height - fitH) / 2.0)
        return (NSRect(x: x, y: y, width: fitW, height: fitH), false)
    }

    private func resolveAntigravityWindowBounds() -> (NSRect, Bool)? {
        if let live = findLiveAntigravityWindow() {
            return live
        }
        if let saved = readSavedWindowState() {
            return saved
        }
        return nil
    }

    private func findLiveAntigravityWindow() -> (NSRect, Bool)? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        let myPID = Int(ProcessInfo.processInfo.processIdentifier)
        var bestRect: CGRect?
        var bestArea: CGFloat = 0

        for item in list {
            if let pid = item[kCGWindowOwnerPID as String] as? Int, pid == myPID {
                continue
            }
            let owner = (item[kCGWindowOwnerName as String] as? String ?? "").lowercased()
            if owner != "antigravity" {
                continue
            }
            let layer = item[kCGWindowLayer as String] as? Int ?? 0
            if layer != 0 {
                continue
            }
            guard let boundsDict = item[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else {
                continue
            }
            if rect.width < 320 || rect.height < 240 {
                continue
            }
            let area = rect.width * rect.height
            if area > bestArea {
                bestArea = area
                bestRect = rect
            }
        }

        guard let topLeftRect = bestRect else { return nil }
        let cocoaRect = convertTopLeftRectToCocoa(
            x: Double(topLeftRect.origin.x),
            y: Double(topLeftRect.origin.y),
            w: Double(topLeftRect.size.width),
            h: Double(topLeftRect.size.height)
        )
        return clampAndClassifyWindow(cocoaRect)
    }

    private func readSavedWindowState() -> (NSRect, Bool)? {
        let statePath = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Application Support/Antigravity/window_state.json")
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: statePath)),
              let state = try? JSONDecoder().decode(AntigravityWindowState.self, from: data) else {
            return nil
        }

        let w = state.width ?? 0
        let h = state.height ?? 0
        guard w >= 320, h >= 240 else { return nil }

        let cocoaRect = convertTopLeftRectToCocoa(
            x: state.x ?? 0,
            y: state.y ?? 0,
            w: w,
            h: h
        )
        let scr = screenForRect(cocoaRect) ?? NSScreen.main ?? NSScreen.screens.first
        if (state.isFullScreen == true), let fullFrame = scr?.frame {
            return (fullFrame, true)
        }
        if (state.isMaximized == true), let visFrame = scr?.visibleFrame {
            return (visFrame, true)
        }
        return clampAndClassifyWindow(cocoaRect)
    }

    private func convertTopLeftRectToCocoa(x: Double, y: Double, w: Double, h: Double) -> NSRect {
        let primaryHeight = Double(NSScreen.screens.first?.frame.height ?? (NSScreen.main?.frame.height ?? 900.0))
        let cocoaY = primaryHeight - (y + h)
        return NSRect(x: x, y: cocoaY, width: w, height: h)
    }

    private func clampAndClassifyWindow(_ rawRect: NSRect) -> (NSRect, Bool) {
        let scr = screenForRect(rawRect) ?? NSScreen.main ?? NSScreen.screens.first
        guard let targetScreen = scr else { return (rawRect, false) }

        let vis = targetScreen.visibleFrame
        let full = targetScreen.frame
        let edgeFull = abs(rawRect.width - full.width) <= 8 && abs(rawRect.height - full.height) <= 8
        let edgeVis = abs(rawRect.width - vis.width) <= 8 && abs(rawRect.height - vis.height) <= 8
        let isEdge = edgeFull || edgeVis

        var clamped = rawRect
        if clamped.width > full.width { clamped.size.width = vis.width }
        if clamped.height > full.height { clamped.size.height = vis.height }
        if clamped.maxX > full.maxX { clamped.origin.x = full.maxX - clamped.width }
        if clamped.maxY > full.maxY { clamped.origin.y = full.maxY - clamped.height }
        if clamped.minX < full.minX { clamped.origin.x = full.minX }
        if clamped.minY < full.minY { clamped.origin.y = full.minY }

        return (clamped, isEdge)
    }

    private func screenForRect(_ rect: NSRect) -> NSScreen? {
        let center = NSPoint(x: rect.midX, y: rect.midY)
        if let hit = NSScreen.screens.first(where: { NSMouseInRect(center, $0.frame, false) }) {
            return hit
        }
        return NSScreen.screens.max { a, b in
            a.frame.intersection(rect).area < b.frame.intersection(rect).area
        }
    }

    private func activeMouseScreen() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(loc, $0.frame, false) }
    }
}

private extension NSRect {
    var area: CGFloat {
        guard !isEmpty else { return 0 }
        return width * height
    }
}

private func expandUserPath(_ raw: String) -> String {
    var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if path.hasPrefix("~/") {
        path = (NSHomeDirectory() as NSString).appendingPathComponent(String(path.dropFirst(2)))
    }
    path = path.replacingOccurrences(of: "$HOME", with: NSHomeDirectory())
    return (path as NSString).standardizingPath
}

private func splitShellArgs(_ input: String) -> [String] {
    var args: [String] = []
    var current = ""
    var quoteChar: Character?
    var hasToken = false

    for ch in input {
        if let q = quoteChar {
            if ch == q {
                quoteChar = nil
            } else {
                current.append(ch)
            }
            hasToken = true
        } else if ch == "\"" || ch == "'" {
            quoteChar = ch
            hasToken = true
        } else if ch == " " || ch == "\t" {
            if hasToken {
                args.append(current)
                current = ""
                hasToken = false
            }
        } else {
            current.append(ch)
            hasToken = true
        }
    }
    if hasToken {
        args.append(current)
    }
    return args
}

private func buildLaunchArguments(configArgs: String?, extraArgs: [String]) -> [String] {
    let cfgTokens = splitShellArgs(configArgs ?? "")
    let hasRemoteDebugInExtra = extraArgs.contains { $0.lowercased().contains("--remote-debugging-port") }

    var merged: [String] = []
    for token in cfgTokens {
        if hasRemoteDebugInExtra && token.lowercased() == "--remote-debugging-port=0" {
            continue
        }
        merged.append(token)
    }
    merged.append(contentsOf: extraArgs)
    return merged
}

private var singleInstanceLockFd: Int32 = -1

private func acquireSingleInstanceLock() -> Bool {
    let lockPath = "/tmp/antigravity-splash-\(getuid()).lock"
    let fd = open(lockPath, O_CREAT | O_RDWR, 0o600)
    if fd < 0 { return true }
    if flock(fd, LOCK_EX | LOCK_NB) != 0 {
        close(fd)
        return false
    }
    singleInstanceLockFd = fd
    return true
}

private func resolveAssetsAndConfig() -> (root: URL, indexHtml: URL, config: SplashConfig)? {
    let fm = FileManager.default
    var candidateRoots: [URL] = []

    if let resURL = Bundle.main.resourceURL {
        candidateRoots.append(resURL)
    }
    let execURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
    let execDir = execURL.deletingLastPathComponent()
    candidateRoots.append(execDir)
    candidateRoots.append(execDir.deletingLastPathComponent())
    candidateRoots.append(execDir.deletingLastPathComponent().deletingLastPathComponent())
    candidateRoots.append(execDir.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent())
    candidateRoots.append(URL(fileURLWithPath: fm.currentDirectoryPath))

    var chosenRoot: URL?
    var chosenIndex: URL?
    for dir in candidateRoots {
        let idx = dir.appendingPathComponent("index.html")
        if fm.fileExists(atPath: idx.path) {
            chosenRoot = dir
            chosenIndex = idx
            break
        }
    }

    guard let root = chosenRoot, let indexURL = chosenIndex else {
        return nil
    }

    var cfg = SplashConfig.default()
    let userConfigURL = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent(".config/antigravity-splash/config.json")
    let localConfigURL = root.appendingPathComponent("config.json")

    let configURL = fm.fileExists(atPath: userConfigURL.path) ? userConfigURL : localConfigURL
    if let data = try? Data(contentsOf: configURL),
       let parsed = try? JSONDecoder().decode(SplashConfig.self, from: data) {
        cfg = parsed
    }

    return (root, indexURL, cfg)
}

// Entry Point
let cliArgs = Array(CommandLine.arguments.dropFirst())
var previewOnly = false
var extraArgs: [String] = []

for arg in cliArgs {
    let lower = arg.lowercased()
    if lower == "--preview" || lower == "-p" {
        previewOnly = true
    } else if arg.hasPrefix("-psn_") {
        // Ignore macOS LaunchServices process serial number flag
        continue
    } else {
        extraArgs.append(arg)
    }
}

if !previewOnly && !acquireSingleInstanceLock() {
    exit(0)
}

guard let resolved = resolveAssetsAndConfig() else {
    fputs("Error: index.html not found.\n", stderr)
    exit(1)
}

let app = NSApplication.shared
let delegate = SplashAppDelegate(
    config: resolved.config,
    resourceRoot: resolved.root,
    indexHtmlURL: resolved.indexHtml,
    previewOnly: previewOnly,
    extraArgs: extraArgs
)
app.delegate = delegate
app.run()
