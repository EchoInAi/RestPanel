import AppKit
import SwiftUI
import UserNotifications
import RestCore

@main
struct RestPanelMain {
    @MainActor static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { application.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem!
    private let brandImage = ClosedEyesGeometry.menuImage()
    private var mainWindow: NSWindow?
    private var floatingWindow: NSPanel?
    private var previewWindow: NSWindow?
    private var screenObserver: NSObjectProtocol?
    private let model = AppModel.shared
    private lazy var restController = RestWindowController(model: model)

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !model.isDemo, let id = Bundle.main.bundleIdentifier,
           let existing = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            existing.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
            exit(0) // Do not run the strict-break termination guard in a duplicate process.
        }
        UNUserNotificationCenter.current().delegate = self
        makeMainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        model.openMain = { [weak self] in self?.showMain() }
        model.previewBreak = { [weak self] in self?.showPreview() }
        model.onUpdate = { [weak self] in self?.refresh() }
        model.startClock()
        refresh()
        if !model.started || model.isDemo { showMain() }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.restController.rebuildForScreens(); self?.fitFloatingWindow() }
        }
        if CommandLine.arguments.contains("--smoke-test") {
            // Bounded, non-locking UI render for local/CI verification.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.captureSmokeImages() }
            let duration: Double = ProcessInfo.processInfo.environment["RESTPANEL_SMOKE_FOCUS"] == "overview" ? 2 : 10
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { NSApp.terminate(nil) }
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        model.strict ? .terminateCancel : .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) {
        restController.close(); model.persist()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !model.blockingRest { showMain() }
        return true
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner])
    }
    private func makeMainMenu() {
        let menu = NSMenu()
        let item = NSMenuItem(); menu.addItem(item)
        let appMenu = NSMenu(); item.submenu = appMenu
        appMenu.addItem(withTitle: L("关于到点"), action: #selector(showAbout), keyEquivalent: "").target = self
        appMenu.addItem(withTitle: L("偏好设置…"), action: #selector(showSettings), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("退出到点"), action: #selector(quit), keyEquivalent: "q").target = self
        let viewItem = NSMenuItem(); menu.addItem(viewItem)
        let view = NSMenu(title: L("窗口")); viewItem.submenu = view
        view.addItem(withTitle: L("概览"), action: #selector(showDashboard), keyEquivalent: "1").target = self
        view.addItem(withTitle: L("使用统计"), action: #selector(showStatistics), keyEquivalent: "2").target = self
        view.addItem(withTitle: L("关闭窗口"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let editItem = NSMenuItem(); menu.addItem(editItem)
        let edit = NSMenu(title: L("编辑")); editItem.submenu = edit
        for (title, action, key) in [(L("剪切"), "cut:", "x"), (L("复制"), "copy:", "c"), (L("粘贴"), "paste:", "v"), (L("全选"), "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        NSApp.mainMenu = menu
    }
    @objc private func statusClicked() {
        guard !model.strict else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: L("打开到点"), action: #selector(showDashboard), keyEquivalent: "").target = self
            menu.addItem(withTitle: L("偏好设置…"), action: #selector(showSettings), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: L("退出"), action: #selector(quit), keyEquivalent: "").target = self
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else { showMain() }
    }
    @objc private func showDashboard() { model.selectedPage = "概览"; showMain() }
    @objc private func showSettings() { model.selectedPage = "偏好设置"; showMain() }
    @objc private func showStatistics() { model.selectedPage = "使用统计"; showMain() }
    @objc private func showAbout() { model.selectedPage = "关于"; showMain() }
    @objc private func quit() { if !model.strict { NSApp.terminate(nil) } }

    func showMain() {
        guard !model.blockingRest else { return }
        if mainWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 742),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = L("到点")
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarSeparatorStyle = .none
            window.titlebarAppearsTransparent = true
            window.backgroundColor = .windowBackgroundColor
            window.appearance = NSAppearance(named: model.settings.theme.scheme == .light ? .aqua : .darkAqua)
            window.contentView = NSHostingView(rootView: RootView(model: model))
            window.minSize = NSSize(width: 860, height: 660)
            window.isReleasedWhenClosed = false
            window.center()
            if model.isDemo {
                if ProcessInfo.processInfo.environment["RESTPANEL_COMPACT_PREVIEW"] == "1" {
                    window.setContentSize(NSSize(width: 860, height: 660))
                }
            } else {
                window.setFrameAutosaveName("RestPanelMain")
            }
            mainWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }
    private func showPreview() {
        guard !model.resting else { return }
        if previewWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 650),
                                  styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = L("休息画面预览 · 不会限制操作")
            window.minSize = NSSize(width: 580, height: 490)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: BreakView(model: model, preview: true, closePreview: { [weak self] in self?.previewWindow?.close() }))
            window.center(); previewWindow = window
        }
        previewWindow?.makeKeyAndOrderFront(nil)
    }
    private func refresh() {
        let appearance: NSAppearance.Name = model.settings.theme.scheme == .light ? .aqua : .darkAqua
        if let window = mainWindow, window.appearance?.name != appearance {
            window.appearance = NSAppearance(named: appearance)
        }
        statusItem.button?.title = model.started ? "  \(model.remainingText)" : L("  到点")
        statusItem.button?.image = brandImage
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.toolTip = model.statusText + L(" · 点击打开，右键退出")
        if model.blockingRest {
            mainWindow?.orderOut(nil); previewWindow?.orderOut(nil)
            floatingWindow?.orderOut(nil)
            restController.show()
        } else {
            restController.close()
            if model.settings.floatingClock { showFloating() }
            else { floatingWindow?.orderOut(nil) }
        }
    }
    private func showFloating() {
        if floatingWindow == nil {
            let panel = NSPanel(contentRect: NSRect(x: 40, y: 120, width: 240, height: 78), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isFloatingPanel = true; panel.level = .floating
            panel.isMovableByWindowBackground = true
            panel.hidesOnDeactivate = false
            panel.backgroundColor = .clear; panel.isOpaque = false
            panel.hasShadow = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let view = NSHostingView(rootView: FloatingClockView(model: model))
            view.wantsLayer = true; view.layer?.cornerRadius = 14; view.layer?.masksToBounds = true
            panel.contentView = view
            panel.setFrameAutosaveName("RestPanelFloating")
            floatingWindow = panel
        }
        fitFloatingWindow()
        // Reordering this panel every second can interrupt native menu tracking.
        // Its floating level already keeps it above ordinary windows.
        if floatingWindow?.isVisible == false { floatingWindow?.orderFrontRegardless() }
    }
    private func fitFloatingWindow() {
        guard let window = floatingWindow else { return }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }), let screen = NSScreen.main {
            window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 24, y: screen.visibleFrame.minY + 40))
        }
    }
    private func captureSmokeImages() {
        guard let directory = ProcessInfo.processInfo.environment["RESTPANEL_SMOKE_DIR"] else { return }
        let path = URL(fileURLWithPath: directory, isDirectory: true)
        func shot(_ name: String) -> String {
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.18"
            return "\(name)-codex-\(TimerEngine.dayKey(Date()))-v\(version).png"
        }
        try? FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
        func capture(_ view: NSView?, _ name: String) {
            guard let view, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: path.appendingPathComponent(name))
            }
        }
        capture(mainWindow?.contentView, shot("overview"))
        if ProcessInfo.processInfo.environment["RESTPANEL_SMOKE_FOCUS"] == "overview" {
            print("Overview smoke completed: tracking=\(model.settings.tracking.rawValue); language=\(L10n.language)")
            return
        }
        if ProcessInfo.processInfo.environment["RESTPANEL_SMOKE_FOCUS"] == "themes" {
            // Exercise live transitions, including switching between top and side navigation.
            let start = model.engine.workRemaining
            let sequence: [(AppTheme, String)] = [(.midnight, "midnight"), (.paper, "paper"), (.dopamine, "dopamine")]
            for (index, item) in sequence.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(index)) { [weak self] in
                    self?.model.change(\.theme, to: item.0)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) + 0.65) { [weak self] in
                    guard let self, self.model.settings.theme == item.0,
                          self.model.engine.workRemaining == start, !self.model.blockingRest else { return }
                    capture(self.mainWindow?.contentView, shot(item.1))
                    print("Theme switch OK: \(item.1), remaining=\(start)")
                }
            }
            return
        }
        func capturePanel<V: View>(_ content: V, name: String) {
            let host = NSHostingView(rootView: content)
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: model.settings.theme.scheme == .light ? .aqua : .darkAqua)
            window.contentView = host
            window.orderFront(nil)
            host.layoutSubtreeIfNeeded()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                capture(host, name)
                window.orderOut(nil)
            }
        }
        capturePanel(TimingPopover(model: model), name: shot("timing"))
        capturePanel(DNDPopover(model: model), name: shot("dnd"))
        capturePanel(NotificationSettingsView(model: model).padding(20).frame(width: 520)
            .background(model.settings.theme.surface).foregroundStyle(model.settings.theme.ink)
            .preferredColorScheme(model.settings.theme.scheme), name: shot("notifications"))
        showPreview()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            capture(self?.previewWindow?.contentView, shot("break"))
            self?.previewWindow?.orderOut(nil)
            self?.model.selectedPage = "偏好设置"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            capture(self?.mainWindow?.contentView, shot("settings"))
            func findScroll(_ view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView { return scroll }
                for child in view.subviews { if let scroll = findScroll(child) { return scroll } }
                return nil
            }
            if let root = self?.mainWindow?.contentView, let scroll = findScroll(root), let document = scroll.documentView {
                document.scroll(NSPoint(x: 0, y: max(0, document.bounds.height - scroll.contentView.bounds.height)))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                capture(self?.mainWindow?.contentView, shot("shortcuts"))
                self?.model.selectedPage = "使用统计"
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            capture(self?.mainWindow?.contentView, shot("statistics"))
            self?.model.selectedPage = "关于"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            capture(self?.mainWindow?.contentView, shot("about"))
            self?.model.prepareReminderPreview()
            self?.model.selectedPage = "概览"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self else { return }
            capture(self.mainWindow?.contentView, shot("reminder-break"))
            capturePanel(WelcomeView(model: self.model), name: shot("welcome"))
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: UInt32.max)!)
            print("RestPanel UI smoke completed: 11 views; language=\(L10n.language); blockingRest=\(self.model.blockingRest); screens=\(NSScreen.screens.count); inputIdleReadable=\(idle.isFinite && idle >= 0)")
        }
    }
}

final class RestWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func performClose(_ sender: Any?) {}
    override func cancelOperation(_ sender: Any?) {}
}

@MainActor
final class RestWindowController {
    private let model: AppModel
    private var windows: [NSWindow] = []
    private var keyMonitor: Any?
    private var holdTimer: Timer?
    private var holdState: EmergencyHold?
    private var previousOptions: NSApplication.PresentationOptions?
    private var previousApp: NSRunningApplication?
    private var activationObserver: NSObjectProtocol?
    init(model: AppModel) { self.model = model }
    func show() {
        guard windows.isEmpty else { return }
        previousApp = NSWorkspace.shared.frontmostApplication
        if model.strict {
            previousOptions = NSApp.presentationOptions
            NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication]
        }
        createWindows()
        installEmergencyExit()
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.model.strict else { return }
                self.holdState?.reset(); self.model.emergencyProgress = 0
                self.windows.forEach { $0.orderFrontRegardless() }
                self.windows.first?.makeKey()
            }
        }
    }
    private func createWindows() {
        for screen in NSScreen.screens {
            let window = RestWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.backgroundColor = .black
            window.isOpaque = true; window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: BreakView(model: model))
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless(); windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
        windows.first?.makeKeyAndOrderFront(nil)
    }
    func rebuildForScreens() {
        guard !windows.isEmpty else { return }
        windows.forEach { $0.orderOut(nil) }; windows = []
        holdState?.reset(); model.emergencyProgress = 0
        createWindows()
    }
    func close() {
        guard !windows.isEmpty || previousOptions != nil else { return }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor); self.keyMonitor = nil }
        if let activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(activationObserver); self.activationObserver = nil }
        holdTimer?.invalidate(); holdTimer = nil; holdState = nil
        model.emergencyProgress = 0
        windows.forEach { $0.orderOut(nil) }; windows = []
        if let previousOptions { NSApp.presentationOptions = previousOptions; self.previousOptions = nil }
        if let previousApp, previousApp.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp.activate(options: [.activateIgnoringOtherApps])
        }
        previousApp = nil
    }
    private func installEmergencyExit() {
        let shortcut = model.settings.emergencyShortcut
        holdState = EmergencyHold(shortcut: shortcut)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            let modifiers = EmergencyShortcut.modifierMask(event.modifierFlags)
            let phase: EmergencyHold.Event = event.type == .keyDown ? .down : event.type == .keyUp ? .up : .modifiersChanged
            let consumed = self.holdState?.receive(keyCode: event.keyCode, modifiers: modifiers, event: phase,
                                                  at: ProcessInfo.processInfo.systemUptime) ?? false
            return consumed ? nil : event
        }
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.model.emergencyProgress = self.holdState?.progress(at: ProcessInfo.processInfo.systemUptime,
                    active: NSApp.isActive, modifiers: EmergencyShortcut.modifierMask(NSEvent.modifierFlags)) ?? 0
                if self.model.emergencyProgress >= 1 { self.model.emergencyExit() }
            }
        }
        RunLoop.main.add(holdTimer!, forMode: .common)
    }
}

@MainActor
final class NoticeController {
    static let shared = NoticeController()
    private var panel: NSPanel?
    private var dismissal: DispatchWorkItem?
    func show(title: String, body: String) {
        dismissal?.cancel(); panel?.orderOut(nil)
        guard let screen = NSScreen.main else { return }
        let panel = NSPanel(contentRect: NSRect(x: screen.visibleFrame.maxX - 392, y: screen.visibleFrame.maxY - 124, width: 368, height: 100),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating; panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear; panel.isOpaque = false; panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView:
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: "leaf.fill").font(.headline)
                Text(body).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(16).frame(width: 368, height: 100, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12)).preferredColorScheme(.dark))
        panel.orderFrontRegardless(); self.panel = panel
        let work = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: work)
    }
}
