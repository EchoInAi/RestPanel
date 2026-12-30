import AppKit
import SwiftUI
import Combine
import ServiceManagement
import UserNotifications
import RestCore

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()
    @Published private(set) var engine: TimerEngine
    @Published var now = Date()
    @Published var selectedPage = "概览"
    @Published var banner: String?
    @Published var settingsFeedback: String?
    @Published var shortcutFeedback: String?
    @Published var shortcutHasConflict = false
    private var feedbackDismissal: DispatchWorkItem?
    @Published var errorMessage: String?
    @Published var emergencyProgress: Double = 0
    @Published var customImage: NSImage?
    @Published var loginEnabled = false
    @Published var loginNeedsApproval = false
    @Published var showingWelcome = false
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined
    @Published var notificationFeedback: String?
    let isDemo: Bool
    let dataDirectory: URL
    private var clock: Timer?
    private var lastPersist = Date.distantPast
    private var unavailableReasons = Set<String>()
    private var observers: [NSObjectProtocol] = []
    var onUpdate: (() -> Void)?
    var openMain: (() -> Void)?
    var previewBreak: (() -> Void)?

    var settings: RestCore.Settings { engine.settings }
    var started: Bool { settings.hasStarted }
    var resting: Bool { engine.rest != nil }
    var blockingRest: Bool { engine.rest.map { !$0.isReminderOnly } ?? false }
    var reminderRest: Bool { engine.rest?.isReminderOnly == true }
    var strict: Bool { engine.rest?.strict ?? false }
    var today: DayStats { engine.statistics[TimerEngine.dayKey(now)] ?? DayStats() }
    var remainingText: String { Self.time(engine.remaining(at: now)) }
    var statusText: String {
        if engine.preparingFocus { return L("准备专注") }
        if !started { return L("准备开始") }
        if resting { return reminderRest ? L("休息计时中 · 仅提醒") : L("休息中") }
        if engine.paused { return L("计时已暂停") }
        if engine.isDND(at: now) { return L("暂勿打扰") }
        if engine.isAway { return L("离开中 · 暂停累计") }
        return settings.mode == .interval ? L("距离下次休息") : L("本轮专注剩余")
    }

    private init() {
        isDemo = CommandLine.arguments.contains("--preview") || CommandLine.arguments.contains("--smoke-test")
        if let override = ProcessInfo.processInfo.environment["RESTPANEL_DATA_DIR"] {
            dataDirectory = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            dataDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("RestPanel", isDirectory: true)
        }
        let file = dataDirectory.appendingPathComponent("state.json")
        if !isDemo, FileManager.default.fileExists(atPath: file.path) {
            do {
                let data = try Data(contentsOf: file)
                engine = try JSONDecoder().decode(TimerEngine.self, from: data)
            } catch {
                engine = TimerEngine()
                errorMessage = L("无法读取上次记录，已使用默认设置。原记录文件会保留备份。")
                let backup = dataDirectory.appendingPathComponent("state-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.copyItem(at: file, to: backup)
            }
        } else { engine = TimerEngine() }
        if isDemo && CommandLine.arguments.contains("--smoke-test") {
            var demoSettings = settings
            demoSettings.hasStarted = true
            if ProcessInfo.processInfo.environment["RESTPANEL_PREVIEW_TRACKING"] == "continuous" {
                demoSettings.tracking = .continuous
            }
            if let name = ProcessInfo.processInfo.environment["RESTPANEL_PREVIEW_THEME"], let theme = AppTheme(rawValue: name) {
                demoSettings.theme = theme
            }
            engine = TimerEngine(settings: demoSettings)
        }
        _ = engine.resume(at: now)
        customImage = NSImage(contentsOf: dataDirectory.appendingPathComponent("wallpaper.jpg"))
        refreshLoginStatus()
        refreshNotificationStatus()
    }

    func startClock() {
        observeSystem()
        clock = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(clock!, forMode: .common)
    }

    func tick() {
        now = Date()
        guard !isDemo else { onUpdate?(); return }
        // kCGAnyInputEventType: queries elapsed input time, never input contents.
        let allIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState,
            eventType: CGEventType(rawValue: UInt32.max)!)
        let events = engine.tick(at: now, idleSeconds: allIdle, unavailable: !unavailableReasons.isEmpty)
        handle(events)
        onUpdate?()
        if now.timeIntervalSince(lastPersist) >= 15 || !events.isEmpty { persist() }
    }

    func begin() {
        guard !isDemo else { banner = L("这是界面预览。正常打开 App 后可开始自动监测。"); return }
        showingWelcome = true
    }
    func prepareReminderPreview() {
        guard isDemo else { return }
        var s = settings
        s.hasStarted = true; s.mode = .pomodoro; s.focusMinutes = 1; s.reminderStyle = .soundOnly
        engine = TimerEngine(settings: s)
        let start = Date().addingTimeInterval(-60)
        _ = engine.resume(at: start)
        for second in 1...60 { _ = engine.tick(at: start.addingTimeInterval(Double(second)), idleSeconds: 0) }
        now = Date(); onUpdate?()
    }
    func finishWelcome(style: ReminderStyle) {
        guard !isDemo else { showingWelcome = false; return }
        change(\.reminderStyle, to: style)
        if started { showingWelcome = false; return }
        var s = settings; s.hasStarted = true
        _ = engine.updateSettings(s)
        if s.mode == .pomodoro { _ = engine.setPaused(false, at: Date()) }
        _ = engine.resume(at: Date())
        showingWelcome = false
        requestNotifications()
        persist(); onUpdate?()
    }
    func change<T>(_ path: WritableKeyPath<RestCore.Settings, T>, to value: T) {
        var s = settings; s[keyPath: path] = value
        s.validate()
        guard s != settings else { return }
        let modeChanged = s.mode != settings.mode
        let restart = s.changesCurrentCycle(from: settings)
        if engine.updateSettings(s, at: Date()) {
            if modeChanged {
                feedbackDismissal?.cancel()
                settingsFeedback = nil
                banner = nil
            }
            persist(); onUpdate?()
            if restart && !engine.preparingFocus {
                feedback(engine.paused ? L("已保存 · 新时长已就绪，仍保持暂停") : L("已保存 · 已按新时长重新计时"))
            }
        }
    }
    func restart() {
        if engine.restartCycle(at: Date()) {
            persist(); onUpdate?()
            feedback(engine.paused ? L("本轮已重置 · 仍保持暂停") : L("已重新开始本轮 · 今日统计保留"))
        }
    }
    @discardableResult func setEmergencyShortcut(_ shortcut: EmergencyShortcut) -> Bool {
        guard !resting else { return false }
        if let message = shortcut.conflictMessage() {
            shortcutHasConflict = true; shortcutFeedback = L(message)
            return false
        }
        change(\.emergencyShortcut, to: shortcut)
        shortcutHasConflict = false
        shortcutFeedback = L("已保存 %@ · 未检测到当前系统全局占用。", shortcut.display)
        return true
    }
    private func feedback(_ text: String) {
        feedbackDismissal?.cancel()
        settingsFeedback = text
        let work = DispatchWorkItem { [weak self] in self?.settingsFeedback = nil }
        feedbackDismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }
    func binding<T>(_ path: WritableKeyPath<RestCore.Settings, T>) -> Binding<T> {
        Binding(get: { self.settings[keyPath: path] }, set: { self.change(path, to: $0) })
    }
    func pause() {
        _ = engine.setPaused(!engine.paused, at: Date()); persist(); onUpdate?()
    }
    func startFocus() {
        guard settings.mode == .pomodoro, !resting, engine.paused else { return }
        guard started else { begin(); return }
        _ = engine.setPaused(false, at: Date())
        persist(); onUpdate?()
    }
    func dnd(_ minutes: Double?) {
        _ = engine.setDND(minutes: minutes, at: Date()); persist(); onUpdate?()
    }
    func emergencyExit() {
        handle(engine.emergencyExit(at: Date())); emergencyProgress = 0; persist(); onUpdate?()
    }
    func skip() {
        if engine.skipFlexibleBreak(at: Date()) { persist(); onUpdate?() }
    }
    func refreshLoginStatus() {
        loginEnabled = SMAppService.mainApp.status == .enabled
        loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval
    }
    func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor in self?.notificationStatus = settings.authorizationStatus }
        }
    }
    func requestNotifications() {
        guard !isDemo else { notificationFeedback = L("预览模式不会申请系统权限。"); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] _, error in
            Task { @MainActor in
                self?.refreshNotificationStatus()
                if let error { self?.notificationFeedback = L("通知授权失败：%@", error.localizedDescription) }
            }
        }
    }
    func openNotificationSettings() {
        guard !isDemo, let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?app.restpanel.desktop") else { return }
        NSWorkspace.shared.open(url)
    }
    func testReminder() {
        guard !isDemo else { notificationFeedback = L("预览模式不会发送通知或播放声音。"); return }
        notify(L("到点 · 测试提醒"), L("这是一条测试提醒，不会启动休息或改变倒计时。"))
        notificationFeedback = L("已显示应用内提醒；系统通知取决于授权和系统专注模式。")
    }
    func setLogin(_ enabled: Bool) {
        guard !isDemo else { return }
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            refreshLoginStatus()
        } catch {
            refreshLoginStatus()
            errorMessage = L("登录自启动设置失败：%@。请先把 App 放到「应用程序」，再重试。", error.localizedDescription)
        }
    }

    func chooseImage() {
        guard !resting else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.jpeg, .png, .heic, .tiff]
        panel.allowsMultipleSelection = false
        panel.prompt = L("用作休息背景")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            guard (attrs[.size] as? NSNumber)?.intValue ?? 0 <= 30_000_000,
                  let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else {
                throw NSError(domain: "RestPanel", code: 1, userInfo: [NSLocalizedDescriptionKey: L("请选择小于 30 MB 的有效图片。")])
            }
            // Normalize and downsample once; the original file/path is never persisted.
            let scale = min(1, 3840 / max(image.size.width, image.size.height))
            let size = NSSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            image.draw(in: NSRect(origin: .zero, size: size))
            NSGraphicsContext.restoreGraphicsState()
            guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) else { return }
            if !isDemo {
                try FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
                try data.write(to: dataDirectory.appendingPathComponent("wallpaper.jpg"), options: .atomic)
            }
            customImage = NSImage(data: data)
            change(\.background, to: .custom)
        } catch { errorMessage = error.localizedDescription }
    }

    func persist() {
        guard !isDemo else { return }
        do {
            try FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(engine).write(to: dataDirectory.appendingPathComponent("state.json"), options: .atomic)
            lastPersist = Date()
        } catch { errorMessage = L("保存失败：%@", error.localizedDescription) }
    }

    func exportStats() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let prefix = L("使用统计-codex-%@-v1.", TimerEngine.dayKey(Date()))
        var revision = 0
        while FileManager.default.fileExists(atPath: downloads.appendingPathComponent("\(prefix)\(revision).csv").path) { revision += 1 }
        panel.directoryURL = downloads
        panel.nameFieldStringValue = "\(prefix)\(revision).csv"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        var csv = L("日期,使用分钟,完成休息,自然休息,完成番茄,紧急退出\n")
        for day in engine.statistics.keys.sorted() {
            let s = engine.statistics[day]!
            csv += "\(day),\(String(format: "%.1f", s.usageSeconds / 60)),\(s.breaksCompleted),\(s.naturalBreaks),\(s.pomodoros),\(s.emergencyExits)\n"
        }
        do { try ("\u{FEFF}" + csv).write(to: url, atomically: true, encoding: .utf8) }
        catch { errorMessage = L("导出失败：%@", error.localizedDescription) }
    }

    private func handle(_ events: [EngineEvent]) {
        for event in events {
            switch event {
            case .warning:
                notify(L("准备休息"), L("约 %@ 秒后进入休息，请保存当前工作。", Int(ceil(engine.workRemaining))))
            case .breakStarted:
                if reminderRest { notify(L("该休息了"), L("看看远处，放松肩膀，喝一口水。")) }
                else {
                    if settings.soundEnabled { NSSound(named: "Glass")?.play() }
                    banner = nil
                }
            case .breakFinished:
                if settings.reminderStyle == .soundOnly { notify(L("休息计时结束"), L("休息完成，开始新的一轮。")) }
                else { banner = nil }
            case .naturalBreak: banner = nil
            case .emergencyExit: banner = L("已紧急退出，本轮休息未计为完成。")
            }
        }
    }
    private func notify(_ title: String, _ body: String) {
        banner = body
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body
        // 本地播放是唯一声音来源，系统通知关闭时同样有效，避免双重提示音。
        if settings.soundEnabled { NSSound(named: "Glass")?.play() }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            guard let error else { return }
            Task { @MainActor in self?.notificationFeedback = L("系统通知未送达：%@。应用内提醒仍可使用。", error.localizedDescription) }
        }
        // A small in-app panel also works when system notifications are disabled.
        NoticeController.shared.show(title: title, body: body)
    }
    private func observeSystem() {
        let center = NSWorkspace.shared.notificationCenter
        let pairs: [(Notification.Name, String, Bool)] = [
            (NSWorkspace.willSleepNotification, "sleep", true),
            (NSWorkspace.didWakeNotification, "sleep", false),
            (NSWorkspace.screensDidSleepNotification, "display", true),
            (NSWorkspace.screensDidWakeNotification, "display", false),
            (NSWorkspace.sessionDidResignActiveNotification, "session", true),
            (NSWorkspace.sessionDidBecomeActiveNotification, "session", false)
        ]
        for (name, reason, unavailable) in pairs {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if unavailable { self.unavailableReasons.insert(reason) }
                    else { self.unavailableReasons.remove(reason) }
                    self.tick(); self.persist()
                }
            })
        }
        // Session notifications above cover user switching. These cover screen lock/unlock.
        for (name, locked) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
            observers.append(DistributedNotificationCenter.default().addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if locked { self.unavailableReasons.insert("locked") }
                    else { self.unavailableReasons.remove("locked") }
                    self.tick(); self.persist()
                }
            })
        }
    }
    static func time(_ seconds: Double) -> String {
        let n = max(0, Int(ceil(seconds)))
        return String(format: "%02d:%02d", n / 60, n % 60)
    }
    static func duration(_ seconds: Double) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? L("%@时%@分", minutes / 60, minutes % 60) : L("%@分钟", minutes)
    }
}
