import AppKit
import SwiftUI
import UserNotifications
import RestCore

struct NotificationSettingsView: View {
    @ObservedObject var model: AppModel
    private var status: String {
        switch model.notificationStatus {
        case .authorized: return L("系统通知已授权")
        case .provisional: return L("系统通知为静默授权")
        case .denied: return L("系统通知已关闭 · 应用内提醒仍可使用")
        case .notDetermined: return L("尚未申请系统通知")
        default: return L("请在系统设置中检查通知")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(status).fixedSize(horizontal: false, vertical: true)
            HStack {
                if model.notificationStatus == .notDetermined {
                    Button(L("允许系统通知")) { model.requestNotifications() }
                }
                Button(L("系统通知设置")) { model.openNotificationSettings() }
                Button(L("测试提醒")) { model.testReminder() }
            }.disabled(model.isDemo)
            if let message = model.notificationFeedback {
                Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }.onAppear { model.refreshNotificationStatus() }
    }
}

struct WelcomeView: View {
    @ObservedObject var model: AppModel
    @ViewState private var style: ReminderStyle = .strict
    @ViewState private var progress = 0.0
    @ViewState private var practiced = false
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                ClosedEyesMark().fill(model.settings.theme.accent).frame(width: 48, height: 24)
                Text(L("选择休息方式")).font(.title2.weight(.semibold))
            }
            Picker(L("休息方式"), selection: $style) {
                Text(L("强制休息")).tag(ReminderStyle.strict)
                Text(L("可跳过休息")).tag(ReminderStyle.flexible)
                Text(L("仅提醒")).tag(ReminderStyle.soundOnly)
            }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
            Text(style == .strict ? L("到点后将全屏休息。先练习紧急退出，练习时不会锁屏。") :
                 style == .flexible ? L("到点显示休息画面，可以跳过本次休息。") : L("到点发出提醒，在后台完成休息倒计时，桌面可继续使用。"))
                .fixedSize(horizontal: false, vertical: true)
            if style == .strict || model.started {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("长按 %@ 5 秒，松开任一键取消。", model.settings.emergencyShortcut.display)).font(.headline)
                    HoldPracticeControl(shortcut: model.settings.emergencyShortcut, progress: $progress, completed: $practiced)
                        .frame(height: 36)
                    ProgressView(value: progress)
                    if practiced { Label(L("练习完成"), systemImage: "checkmark.circle.fill") }
                }.padding(20).background(model.settings.theme.surface, in: RoundedRectangle(cornerRadius: 16))
            }
            HStack {
                Button(L("稍后再说")) { model.showingWelcome = false }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(model.started ? L("完成体验") : L("按此方式开始")) { model.finishWelcome(style: style) }
                    .buttonStyle(.borderedProminent)
                    .disabled(style == .strict && !practiced)
            }
        }.padding(32).frame(width: 560).fixedSize(horizontal: false, vertical: true)
            .background(model.settings.theme.sidebar).foregroundStyle(model.settings.theme.ink)
            .preferredColorScheme(model.settings.theme.scheme).tint(model.settings.theme.accent)
            .onAppear { style = model.settings.reminderStyle }
    }
}

struct HoldPracticeControl: NSViewRepresentable {
    let shortcut: EmergencyShortcut
    @Binding var progress: Double
    @Binding var completed: Bool
    func makeNSView(context: Context) -> HoldPracticeButton {
        let button = HoldPracticeButton()
        button.bezelStyle = .rounded
        button.title = L("点击后练习组合键")
        button.target = button; button.action = #selector(HoldPracticeButton.startPractice)
        return button
    }
    func updateNSView(_ button: HoldPracticeButton, context: Context) {
        button.shortcut = shortcut
        button.onProgress = { progress = $0; if $0 >= 1 { completed = true } }
    }
    static func dismantleNSView(_ button: HoldPracticeButton, coordinator: ()) { button.stopPractice() }
}

final class HoldPracticeButton: NSButton {
    var shortcut = EmergencyShortcut.defaultShortcut
    var onProgress: ((Double) -> Void)?
    private var hold: EmergencyHold?
    private var timer: Timer?
    override var acceptsFirstResponder: Bool { true }
    @objc func startPractice() {
        stopPractice()
        hold = EmergencyHold(shortcut: shortcut)
        title = L("现在按住退出组合键")
        window?.makeFirstResponder(self)
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self else { return }
            let progress = self.hold?.progress(at: ProcessInfo.processInfo.systemUptime,
                active: NSApp.isActive && self.window?.firstResponder === self,
                modifiers: EmergencyShortcut.modifierMask(NSEvent.modifierFlags)) ?? 0
            self.onProgress?(progress)
            if progress >= 1 { self.timer?.invalidate(); self.timer = nil; self.title = L("练习完成") }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }
    func stopPractice() { timer?.invalidate(); timer = nil; hold = nil }
    private func receive(_ event: NSEvent, phase: EmergencyHold.Event) -> Bool {
        hold?.receive(keyCode: event.keyCode, modifiers: EmergencyShortcut.modifierMask(event.modifierFlags),
                      event: phase, at: ProcessInfo.processInfo.systemUptime) ?? false
    }
    override func keyDown(with event: NSEvent) { if !receive(event, phase: .down) { super.keyDown(with: event) } }
    override func keyUp(with event: NSEvent) { if !receive(event, phase: .up) { super.keyUp(with: event) } }
    override func flagsChanged(with event: NSEvent) { _ = receive(event, phase: .modifiersChanged) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if receive(event, phase: .down) { return true }
        return super.performKeyEquivalent(with: event)
    }
    override func resignFirstResponder() -> Bool { hold?.reset(); onProgress?(0); return super.resignFirstResponder() }
}
