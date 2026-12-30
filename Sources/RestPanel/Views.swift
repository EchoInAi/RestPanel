import SwiftUI
import AppKit
import Charts
import RestCore


struct RootView: View {
    @ObservedObject var model: AppModel
    @FocusState private var focusedSidebarPage: String?
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 10) {
                    ClosedEyesMark().fill(accent).frame(width: 30, height: 18).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("到点")).font(.system(size: 17, weight: .semibold))
                        Text(L("自动计时 · 到点休息")).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(2).foregroundStyle(theme.muted)
                    }
                }.padding(.top, 20).padding(.bottom, 12)
                VStack(spacing: 6) {
                    nav("概览", icon: "circle.dotted.circle")
                    nav("使用统计", icon: "chart.bar.xaxis")
                    nav("偏好设置", icon: "slider.horizontal.3")
                    nav("关于", icon: "info.circle")
                }
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    Label(L("退出应用"), systemImage: "power")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).frame(height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.muted)
                .disabled(model.strict)
                .help(model.strict ? L("强制休息期间，请长按 %@ 5 秒紧急退出休息", model.settings.emergencyShortcut.display) : L("退出到点并停止监测（⌘Q）"))
                Text(L("留一点时间，给自己。"))
                    .font(.system(size: 11)).foregroundStyle(theme.muted).padding(.bottom, 8)
            }.padding(20).frame(width: 210).background(theme.sidebar)
            Divider()
            VStack(spacing: 0) {
                HStack {
                    Text(L(model.selectedPage)).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text(L("仅存本机 · 无需联网")).font(.system(size: 11)).foregroundStyle(theme.muted)
                }.padding(.horizontal, 28).frame(height: 56)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if model.isDemo {
                            info(L("这是界面预览，不会监测或限制电脑。正常打开 App 后即可开始使用。"), icon: "eye")
                        } else if !model.started {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(L("让休息成为工作的一部分")).font(.title2.weight(.semibold))
                                Text(L("开始后自动估算使用时长，默认每 30 分钟休息 3 分钟。强制休息时，长按 %@ 5 秒可紧急退出。", model.settings.emergencyShortcut.display))
                                    .foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
                                Button(L("开始自动监测")) { model.begin() }.buttonStyle(.borderedProminent).tint(accent)
                            }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                        }
                        if let message = model.banner {
                            HStack(alignment: .top) {
                                Image(systemName: "bell.badge").foregroundStyle(accent)
                                Text(message).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                                Button { model.banner = nil } label: { Image(systemName: "xmark") }.buttonStyle(.plain).help(L("关闭提示"))
                            }.padding(12).background(surface, in: RoundedRectangle(cornerRadius: 8))
                        }
                        switch model.selectedPage {
                        case "偏好设置": SettingsView(model: model)
                        case "使用统计": StatsView(model: model)
                        case "关于": AboutView(model: model)
                        default: DashboardView(model: model)
                        }
                    }.padding(28)
                }
            }.background(ThemeBackdrop(theme: theme))
        }
        .font(.system(size: 13)).foregroundStyle(theme.ink).tint(accent).preferredColorScheme(theme.scheme).environment(\.appTheme, theme).environment(\.locale, L10n.locale)
        .frame(minWidth: 860, minHeight: 640)
        .sheet(isPresented: $model.showingWelcome) { WelcomeView(model: model) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshNotificationStatus(); model.refreshLoginStatus()
        }
        .onChange(of: model.selectedPage) { page in
            // Native keyboard focus must not stay on Overview after navigation.
            // Keep keyboard navigation available, but move its ring to the current item.
            if focusedSidebarPage != nil { focusedSidebarPage = page }
        }
        .alert(L("到点"), isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button(L("知道了"), role: .cancel) { model.errorMessage = nil }
        } message: { Text(L(model.errorMessage ?? "")) }
    }
    private func nav(_ label: String, icon: String) -> some View {
        Button { model.selectedPage = label } label: {
            Label(L(label), systemImage: icon)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .contentShape(Rectangle())
        }.buttonStyle(SidebarNavigationStyle(selected: model.selectedPage == label, theme: theme))
            .focused($focusedSidebarPage, equals: label)
            .accessibilityAddTraits(model.selectedPage == label ? .isSelected : [])
    }
}

private struct SidebarNavigationStyle: ButtonStyle {
    let selected: Bool
    let theme: AppTheme
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(selected ? theme.selection : theme.ink.opacity(configuration.isPressed ? 0.10 : hovered ? 0.05 : 0))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .fill(theme.ink.opacity(selected && configuration.isPressed ? 0.06 : 0))
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.10), value: hovered)
    }
}

struct DashboardView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    @State private var showingTiming = false
    @State private var showingDND = false
    private var dndActive: Bool { model.engine.isDND(at: model.now) }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Picker(L("工作模式"), selection: model.binding(\.mode)) {
                    Text(L("周期休息")).tag(WorkMode.interval)
                    Text(L("番茄专注")).tag(WorkMode.pomodoro)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 220).disabled(model.resting)
                Spacer()
                TrackingModeMenu(model: model).fixedSize()
            }
            VStack(spacing: 18) {
                HStack(spacing: 7) {
                    Circle().fill(model.engine.paused ? .gray : accent).frame(width: 6, height: 6)
                    Text(model.started && !model.resting && !model.engine.paused && !dndActive && !model.engine.isAway ? (model.settings.mode == .interval ? L("正在工作") : L("正在专注")) : model.statusText).font(.system(size: 12)).foregroundStyle(theme.muted)
                }
                Text(model.remainingText).font(.system(size: 84, weight: theme.clockWeight, design: theme.clockDesign)).monospacedDigit()
                    .minimumScaleFactor(0.7).lineLimit(1)
                Text(model.resting ? L("距离本次休息结束") : L("距离下一次休息")).foregroundStyle(theme.muted)
                Button { showingDND = false; showingTiming.toggle() } label: {
                    HStack(spacing: 10) {
                        Text(L("%@ %@ 分钟 · %@ %@ 分钟", model.settings.mode == .interval ? L("工作") : L("专注"), Int(model.settings.workSeconds / 60), model.settings.mode == .interval ? L("休息") : L("短休息"), Int(model.settings.basicRestSeconds / 60)))
                        Text(L("调整")).foregroundStyle(accent)
                        Image(systemName: "chevron.down").font(.system(size: 9)).foregroundStyle(accent)
                    }.font(.system(size: 12)).padding(.vertical, 8)
                }.buttonStyle(.plain).disabled(model.resting)
                    .popover(isPresented: $showingTiming, arrowEdge: .bottom) { TimingPopover(model: model) }
                HStack(spacing: 12) {
                    if model.reminderRest {
                        Button(L("跳过本次休息计时")) { model.skip() }.buttonStyle(.bordered)
                    } else {
                    Button { if model.started { model.pause() } else { model.begin() } } label: {
                        Label(!model.started ? L("开始计时") : model.engine.paused ? L("继续计时") : L("暂停计时"),
                              systemImage: !model.started || model.engine.paused ? "play.fill" : "pause.fill")
                            .frame(width: 104, height: 34)
                    }.buttonStyle(.plain).background(theme.selection, in: RoundedRectangle(cornerRadius: theme.radius))
                        .disabled(model.resting)
                    }
                    Button { showingTiming = false; showingDND.toggle() } label: {
                        Label(dndActive ? L("勿扰中") : L("暂勿打扰"), systemImage: "moon")
                            .frame(height: 34).padding(.horizontal, 12)
                    }.buttonStyle(.plain).foregroundStyle(dndActive ? accent : theme.muted)
                        .disabled(!model.started || model.resting)
                        .popover(isPresented: $showingDND, arrowEdge: .bottom) { DNDPopover(model: model) }
                    Menu {
                        Button(L("重新开始本轮")) { model.restart() }.disabled(!model.started || model.resting)
                    } label: { Image(systemName: "ellipsis").frame(width: 24, height: 34) }
                        .menuStyle(.borderlessButton).fixedSize().help(L("更多操作"))
                }
                HStack(spacing: 10) {
                    if let until = model.engine.dndUntil, dndActive {
                        Text(L("勿扰剩余 %@", AppModel.time(until.timeIntervalSince(model.now))))
                        Button(L("结束")) { model.dnd(nil) }.buttonStyle(.plain).foregroundStyle(accent)
                    } else { Text(model.reminderRest ? L("仅提醒不会遮挡桌面；计时完成不代表已离开屏幕。") : model.settingsFeedback ?? (model.settings.tracking == .continuous ? L("学习 / 视频计时中 · 无操作也继续累计") : L("休息时，一起提醒你喝口水。"))) }
                }.font(.system(size: 11)).foregroundStyle(theme.muted).frame(height: 18)
            }.frame(maxWidth: .infinity).padding(.top, 52).padding(.bottom, 52)
            Divider()
            HStack(spacing: 28) {
                Label(L("今日使用  %@", AppModel.duration(model.today.usageSeconds)), systemImage: "desktopcomputer")
                Label(L("休息计时 / 自然休息  %@ 次", model.today.breaksCompleted + model.today.naturalBreaks), systemImage: "leaf")
                Spacer()
                Button(L("查看统计")) { model.selectedPage = "使用统计" }.buttonStyle(.plain)
            }.font(.system(size: 11)).foregroundStyle(theme.muted).padding(.top, 20)
        }
    }
}

struct TimingPopover: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("调整时长")).font(.headline)
            HStack {
                ForEach(model.settings.mode == .interval ? [30, 60] : [25, 50], id: \.self) { minutes in
                    Button(L("%@ 分钟", minutes)) {
                        model.change(model.settings.mode == .interval ? \.workMinutes : \.focusMinutes, to: Double(minutes))
                    }
                }
            }
            if model.settings.mode == .interval {
                TimeInput(title: L("工作"), value: model.binding(\.workMinutes), range: 1...240)
                TimeInput(title: L("休息"), value: model.binding(\.restMinutes), range: 1...60)
            } else {
                TimeInput(title: L("专注"), value: model.binding(\.focusMinutes), range: 1...240)
                TimeInput(title: L("短休息"), value: model.binding(\.shortRestMinutes), range: 1...60)
                TimeInput(title: L("长休息"), value: model.binding(\.longRestMinutes), range: 1...120)
                Stepper(L("每 %@ 个番茄长休息", model.settings.longRestEvery), value: model.binding(\.longRestEvery), in: 2...12)
            }
            Divider()
            Text(model.settingsFeedback ?? L("自动保存 · 输入后按回车或移开焦点生效。修改时长会重启本轮，保留统计和暂停状态。"))
                .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
        }.padding(20).background(surface).frame(width: 290).disabled(model.resting).preferredColorScheme(theme.scheme).foregroundStyle(theme.ink).tint(accent).environment(\.appTheme, theme)
    }
}

struct DNDPopover: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    @State private var draft = "30"
    private var minutes: Double? {
        guard let value = Int(draft.trimmingCharacters(in: .whitespaces)), (1...480).contains(value) else { return nil }
        return Double(value)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("暂勿打扰")).font(.headline)
            Text(L("继续记录使用时间，暂缓休息提醒。结束后先预告，再进入休息。"))
                .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(L("30 分钟")) { model.dnd(30) }
                Button(L("60 分钟")) { model.dnd(60) }
            }
            HStack {
                Text(L("自定义"))
                TextField(L("分钟"), text: $draft).textFieldStyle(.roundedBorder).frame(width: 60)
                    .onSubmit { if let minutes { model.dnd(minutes) } }
                Text(L("分钟")).foregroundStyle(theme.muted)
                Spacer()
                Button(model.engine.isDND(at: model.now) ? L("重设") : L("启用")) {
                    if let minutes { model.dnd(minutes) }
                }.disabled(minutes == nil)
            }
            if minutes == nil { Text(L("请输入 1–480 的整数")).font(.caption).foregroundStyle(.orange) }
            if let until = model.engine.dndUntil, until > model.now {
                Divider()
                HStack {
                    Text(L("剩余 %@", AppModel.time(until.timeIntervalSince(model.now)))).monospacedDigit()
                    Spacer()
                    Button(L("结束勿扰")) { model.dnd(nil) }
                }
            }
        }.padding(20).background(surface).frame(width: 300).disabled(model.resting || !model.started).preferredColorScheme(theme.scheme).foregroundStyle(theme.ink).tint(accent).environment(\.appTheme, theme)
    }
}

/// Commit an entire number on Return/blur, never restart once per typed digit.
struct TimeInput: View {
    @Environment(\.appTheme) private var theme
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var unit = L("分钟")
    var step = 1.0
    @State private var draft = ""
    @State private var invalid = false
    @FocusState private var focused: Bool
    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 6) {
                Text(title)
                Spacer(minLength: 8)
                TextField(title, text: $draft)
                    .textFieldStyle(.roundedBorder).frame(width: 56).multilineTextAlignment(.trailing)
                    .focused($focused).onSubmit { commit(); focused = false }
                    .accessibilityLabel(L("%@，单位%@", title, unit))
                Text(unit).font(.caption).foregroundStyle(theme.muted)
                Stepper(title, onIncrement: { adjust(step) }, onDecrement: { adjust(-step) }).labelsHidden()
            }
            if invalid {
                Text(L("请输入 %@–%@ 的整数", Int(range.lowerBound), Int(range.upperBound)))
                    .font(.system(size: 10)).foregroundStyle(.orange)
            }
        }
        .onAppear { draft = String(Int(value)) }
        .onChange(of: value) { updated in draft = String(Int(updated)); invalid = false }
        .onChange(of: focused) { active in if !active { commit() } }
    }
    private func commit() {
        guard let number = Int(draft.trimmingCharacters(in: .whitespaces)), range.contains(Double(number)) else {
            invalid = true; return
        }
        invalid = false
        if value != Double(number) { value = Double(number) }
        draft = String(Int(value))
    }
    private func adjust(_ amount: Double) {
        // Discard any unfinished draft; the stepper operates on the applied value.
        let updated = min(range.upperBound, max(range.lowerBound, value + amount))
        draft = String(Int(updated)); invalid = false; value = updated; focused = false
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(L("找到适合你的节奏")).font(.system(size: 26, weight: .semibold))
            info(L("常用时长与暂勿打扰在概览调整；喝水与休息一起提醒。"), icon: "slider.horizontal.3")
            Button(L("前往概览调整时间")) { model.selectedPage = "概览" }
            settingsGroup(L("外观主题"), icon: "paintpalette") {
                ThemePicker(model: model)
                Text(theme.caption + L(" · 立即保存，当前计时保持不变。"))
                    .font(.caption).foregroundStyle(theme.muted)
            }
            settingsGroup(L("计时与提醒"), icon: "timer") {
                Picker(L("计时方式"), selection: model.binding(\.tracking)) {
                    Text(L("自动监测")).tag(TrackingMode.automatic)
                    Text(L("学习 / 视频：持续计时")).tag(TrackingMode.continuous)
                }
                Text(L("自动监测：无操作满 2 分钟后扣除空闲；持续计时：清醒且未锁屏时累计。"))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
                TimeInput(title: L("提前提醒"), value: model.binding(\.warningSeconds), range: 10...120, unit: L("秒"), step: 10)
                Toggle(L("播放提醒声音"), isOn: model.binding(\.soundEnabled))
                Picker(L("休息方式"), selection: model.binding(\.reminderStyle)) {
                    Text(L("强制休息")).tag(ReminderStyle.strict)
                    Text(L("可跳过休息")).tag(ReminderStyle.flexible)
                    Text(L("仅提醒")).tag(ReminderStyle.soundOnly)
                }
                Text(L("仅提醒会保留休息倒计时并推进番茄轮次，但不遮挡桌面。完成计时不代表已离开屏幕。"))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            settingsGroup(L("通知状态"), icon: "bell") {
                NotificationSettingsView(model: model)
            }
            settingsGroup(L("休息画面"), icon: "rectangle.inset.filled") {
                Picker(L("休息背景"), selection: model.binding(\.background)) {
                    Text(L("跟随主题")).tag(RestCore.BackgroundStyle.theme)
                    Text(L("山间绿意")).tag(RestCore.BackgroundStyle.forest)
                    Text(L("暮色远山")).tag(RestCore.BackgroundStyle.dusk)
                    Text(L("安静纯色")).tag(RestCore.BackgroundStyle.plain)
                    if model.customImage != nil { Text(L("我的壁纸")).tag(RestCore.BackgroundStyle.custom) }
                }
                HStack {
                    Button(L("选择本地图片…")) { model.chooseImage() }
                    Button(L("预览休息画面")) { model.previewBreak?() }
                    Spacer()
                }
            }
            settingsGroup(L("紧急退出快捷键"), icon: "keyboard") {
                Button(L("安全练习退出快捷键")) { model.showingWelcome = true }
                HStack {
                    ShortcutRecorder(model: model).frame(width: 220, height: 30)
                    Button(L("恢复默认")) { model.setEmergencyShortcut(.defaultShortcut) }
                    Spacer()
                }
                Text(L("长按 %@ 5 秒退出本次休息，松开任一键取消。点击录入后按组合键，Esc 取消录入。", model.settings.emergencyShortcut.display))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
                if let message = model.shortcutFeedback {
                    Label(message, systemImage: model.shortcutHasConflict ? "exclamationmark.triangle" : "checkmark.circle")
                        .font(.caption).foregroundStyle(model.shortcutHasConflict ? .orange : accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(L("检查常用系统组合及当前全局占用；部分应用内部快捷键无法检测，建议选择少用组合。"))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            settingsGroup(L("桌面与启动"), icon: "macwindow") {
                Toggle(L("显示可拖动的悬浮倒计时"), isOn: model.binding(\.floatingClock))
                Toggle(L("登录后自动启动"), isOn: Binding(get: { model.loginEnabled }, set: { model.setLogin($0) }))
                    .disabled(model.isDemo)
                if model.loginNeedsApproval {
                    Text(L("请在系统设置 → 通用 → 登录项中允许到点运行。"))
                        .font(.caption).foregroundStyle(.orange)
                }
                Text(L("关闭主窗口后仍会在菜单栏运行。锁屏与睡眠不累计使用，也不会唤醒电脑。"))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }.disabled(model.resting)
    }
    private func settingsGroup<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(accent)
            content()
        }.padding(20).background(surface, in: RoundedRectangle(cornerRadius: 10))
    }

}

struct StatsView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    private var days: [(date: Date, stats: DayStats)] {
        (0..<7).reversed().map { offset in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: model.now)!
            return (date, model.engine.statistics[TimerEngine.dayKey(date)] ?? DayStats())
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("把休息，也算进进步里。")).font(.system(size: 26, weight: .semibold))
                    Text(L("过去 7 天 · 仅记录到点运行期间的数据")).foregroundStyle(theme.muted)
                }
                Spacer()
                Button(L("导出 CSV")) { model.exportStats() }
            }
            HStack(spacing: 12) {
                Metric(title: L("本周使用"), value: AppModel.duration(days.reduce(0) { $0 + $1.stats.usageSeconds }), icon: "desktopcomputer")
                Metric(title: L("本周休息"), value: L("%@ 次", days.reduce(0) { $0 + $1.stats.breaksCompleted + $1.stats.naturalBreaks }), icon: "leaf")
                Metric(title: L("本周番茄"), value: L("%@ 个", days.reduce(0) { $0 + $1.stats.pomodoros }), icon: "timer")
            }
            VStack(alignment: .leading, spacing: 20) {
                Text(L("每日使用时长（分钟）")).font(.headline)
                Chart(days, id: \.date) { day in
                    BarMark(x: .value(L("日期"), day.date, unit: .day), y: .value(L("分钟"), day.stats.usageSeconds / 60))
                        .foregroundStyle(accent.gradient).cornerRadius(4)
                }.chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.day()) } }
                    .chartYScale(domain: 0...max(60, (days.map { $0.stats.usageSeconds / 60 }.max() ?? 0) * 1.1))
                    .frame(height: 200)
                    .overlay {
                        if days.allSatisfy({ $0.stats.usageSeconds == 0 }) {
                            Text(L("开始使用后，这里会记录你的节奏。"))
                                .font(.caption).foregroundStyle(theme.muted)
                        }
                    }
            }.padding(20).background(surface, in: RoundedRectangle(cornerRadius: 12))
            VStack(spacing: 0) {
                HStack { Text(L("日期")); Spacer(); Text(L("使用 / 完成休息 / 自然休息 / 紧急退出")) }
                    .font(.caption).foregroundStyle(theme.muted).padding(.bottom, 12)
                ForEach(days.reversed(), id: \.date) { day in
                    Divider()
                    HStack {
                        Text(day.date.formatted(.dateTime.month().day().locale(L10n.locale)))
                        Spacer()
                        Text("\(AppModel.duration(day.stats.usageSeconds))  /  \(day.stats.breaksCompleted)  /  \(day.stats.naturalBreaks)  /  \(day.stats.emergencyExits)")
                            .monospacedDigit().foregroundStyle(theme.muted)
                    }.padding(.vertical, 12)
                }
            }
            info(L("使用时间按电脑活动估算，空闲满 2 分钟后回扣。休息完成数包含仅提醒模式的计时完成，不证明已离开屏幕。自然休息另行记录。"), icon: "info.circle")
        }
    }
}

struct AboutView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Image(nsImage: NSImage(named: NSImage.applicationIconName) ?? ClosedEyesGeometry.menuImage())
                .resizable().frame(width: 80, height: 80).accessibilityLabel(L("到点 · 闭目图标"))
            Text(L("到点")).font(.largeTitle.weight(.semibold))
            Text(L("%@ · 本地预览版", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.16")).foregroundStyle(theme.muted)
            Text(L("一个安静的 Mac 休息伙伴。自动估算使用时间，在该停一停的时候，为你留出一点空间。"))
                .font(.title3).fixedSize(horizontal: false, vertical: true)
            Divider()
            info(L("完全本地运行。没有账号、广告、遥测或网络请求；不读取屏幕内容，也不保存键盘输入。"), icon: "lock.shield")
            info(L("强制休息是自律辅助，不是系统安全锁。它限制日常应用切换，无法防止系统强制退出或重启。"), icon: "keyboard")
            info(L("长按 %@ 5 秒可紧急退出，可在偏好设置自定义。松开任意按键会取消；本轮休息记为未完成。", model.settings.emergencyShortcut.display), icon: "escape")
            Text(L("快捷键：⌘, 偏好设置 · ⌘1 概览 · ⌘2 统计 · ⌘W 关闭窗口"))
                .font(.caption).foregroundStyle(theme.muted)
            Button(L("打开本地数据文件夹")) {
                try? FileManager.default.createDirectory(at: model.dataDirectory, withIntermediateDirectories: true)
                NSWorkspace.shared.open(model.dataDirectory)
            }
            Text("MIT License · Copyright © 2026 RestPanel contributors")
                .font(.caption).foregroundStyle(theme.muted)
        }
    }
}

struct Metric: View {
    @Environment(\.appTheme) private var theme
    private var surface: Color { theme.surface }
    let title: String
    let value: String
    let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.system(size: 11)).foregroundStyle(theme.muted)
            Text(value).font(.system(size: 22, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(surface, in: RoundedRectangle(cornerRadius: 10))
    }
}

func info(_ message: String, icon: String) -> some View {
    InfoLabel(message: message, icon: icon)
}

private struct InfoLabel: View {
    @Environment(\.appTheme) private var theme
    let message: String
    let icon: String
    var body: some View {
    HStack(alignment: .top, spacing: 10) {
        Image(systemName: icon).foregroundStyle(theme.accent)
        Text(message).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
    }.font(.system(size: 12))
    }
}

struct RestBackground: View {
    let style: RestCore.BackgroundStyle
    let image: NSImage?
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if style == .custom, let image {
                    Image(nsImage: image).resizable().scaledToFill().frame(width: geometry.size.width, height: geometry.size.height).clipped()
                    Color.black.opacity(0.52)
                } else if style == .plain {
                    Color(red: 0.08, green: 0.11, blue: 0.12)
                } else {
                    LinearGradient(colors: style == .dusk
                                   ? [Color(red: 0.22, green: 0.19, blue: 0.29), Color(red: 0.52, green: 0.36, blue: 0.36)]
                                   : [Color(red: 0.09, green: 0.18, blue: 0.20), Color(red: 0.24, green: 0.39, blue: 0.36)],
                                   startPoint: .top, endPoint: .bottom)
                    Circle().fill(Color.white.opacity(0.14)).frame(width: 110, height: 110)
                        .position(x: geometry.size.width * 0.76, y: geometry.size.height * 0.23)
                    ForEach(0..<3) { index in
                        Path { path in
                            let w = geometry.size.width, h = geometry.size.height
                            let base = h * (0.56 + Double(index) * 0.12)
                            path.move(to: CGPoint(x: 0, y: base))
                            path.addCurve(to: CGPoint(x: w, y: base + 50), control1: CGPoint(x: w * 0.3, y: base - 190 + Double(index) * 36), control2: CGPoint(x: w * 0.55, y: base + 140))
                            path.addLine(to: CGPoint(x: w, y: h)); path.addLine(to: CGPoint(x: 0, y: h)); path.closeSubpath()
                        }.fill(Color.black.opacity(0.10 + Double(index) * 0.06))
                    }
                }
            }
        }.ignoresSafeArea()
    }
}

struct BreakView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    private var restInk: Color { model.settings.background == .theme ? theme.ink : .white }
    var preview = false
    var closePreview: (() -> Void)?
    var body: some View {
        ZStack {
            if model.settings.background == .theme {
                ThemeBackdrop(theme: theme, immersive: true).ignoresSafeArea()
            } else {
                RestBackground(style: model.settings.background, image: model.customImage)
            }
            VStack(spacing: 24) {
                HStack {
                    HStack(spacing: 8) {
                        ClosedEyesMark().fill(accent).frame(width: 24, height: 14).accessibilityHidden(true)
                        Text(L("到点"))
                    }.font(.system(size: 15, weight: .medium))
                    Spacer()
                    if preview {
                        Button(L("关闭预览")) { closePreview?() }.buttonStyle(.bordered)
                    } else { Text(model.engine.rest?.longRest == true ? L("长休息") : L("给自己一点时间")).font(.caption) }
                }.foregroundStyle(restInk.opacity(0.85))
                Spacer()
                Image(systemName: "leaf").font(.system(size: 34, weight: .ultraLight)).foregroundStyle(accent)
                Text(L("现在，让眼睛歇一会。")).font(.system(size: 34, weight: .light))
                Text(L("看看远处，放松肩膀，喝一口水。"))
                    .font(.system(size: 15)).foregroundStyle(restInk.opacity(0.85))
                Text(preview ? AppModel.time(model.engine.currentRestSeconds) : model.remainingText)
                    .font(.system(size: 86, weight: theme.clockWeight, design: theme.clockDesign)).monospacedDigit().padding(.vertical, 8)
                Text(preview ? L("画面预览 · 不会限制你的操作") : L("倒计时结束后，自动回到工作"))
                    .font(.system(size: 12)).foregroundStyle(restInk.opacity(0.8))
                if let banner = model.banner, model.resting { Text(banner).font(.callout).foregroundStyle(accent) }
                if !preview && !model.strict { Button(L("跳过本次休息")) { model.skip() }.buttonStyle(.bordered) }
                Spacer()
                VStack(spacing: 8) {
                    if model.emergencyProgress > 0 && !preview {
                        ProgressView(value: model.emergencyProgress).tint(accent).frame(width: 200)
                        Text(L("继续按住 · %@ 秒后紧急退出", max(0, Int(ceil(5 * (1 - model.emergencyProgress))))))
                    } else {
                        Text(L("紧急情况：长按 %@ 5 秒退出", model.settings.emergencyShortcut.display))
                    }
                }.font(.system(size: 11)).foregroundStyle(restInk.opacity(0.8)).frame(height: 36)
            }.padding(40)
        }.foregroundStyle(restInk).preferredColorScheme(model.settings.background == .theme ? theme.scheme : .dark).tint(accent).environment(\.appTheme, theme)
    }
}

struct FloatingClockView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
            Image(systemName: model.resting ? "leaf" : "timer").foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.remainingText).font(.system(size: 26, weight: theme.clockWeight, design: theme.clockDesign)).monospacedDigit()
                Text(model.statusText).font(.system(size: 9)).foregroundStyle(theme.muted)
            }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .frame(maxHeight: .infinity)
                .overlay { FloatingClockDragArea() }
            Button { model.openMain?() } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }.buttonStyle(.plain).help(L("打开到点"))
            Button { model.change(\.floatingClock, to: false) } label: { Image(systemName: "xmark") }.buttonStyle(.plain).help(L("隐藏悬浮钟"))
        }.padding(16).background(theme.sidebar).preferredColorScheme(theme.scheme).foregroundStyle(theme.ink).tint(accent).environment(\.appTheme, theme)
    }
}

/// SwiftUI text can consume the mouse event before background window dragging.
/// Capture it explicitly over the clock area, leaving the buttons unobstructed.
private struct FloatingClockDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ nsView: DragView, context: Context) {}

    final class DragView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .openHand)
        }
    }
}
