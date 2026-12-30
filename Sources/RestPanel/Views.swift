import SwiftUI
import AppKit
import Charts
import RestCore

// Use the property wrapper directly. Some standalone SDKs expose @State without its macro plug-in.
typealias ViewState<Value> = SwiftUI.State<Value>

struct RootView: View {
    @ObservedObject var model: AppModel
    @FocusState private var focusedPage: String?
    @Namespace private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                brand
                Spacer()
                pages
                Spacer()
                themeMenu
                quit
            }.padding(.horizontal, 32).padding(.top, 31).padding(.bottom, 14)
            content
        }.background(theme.base).ignoresSafeArea(.container, edges: .top)
        .font(.system(size: 14)).foregroundStyle(theme.ink).tint(accent).preferredColorScheme(theme.scheme).environment(\.appTheme, theme).environment(\.locale, L10n.locale)
        .frame(minWidth: 860, minHeight: 640)
        .sheet(isPresented: $model.showingWelcome) { WelcomeView(model: model) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshNotificationStatus(); model.refreshLoginStatus()
        }
        .onChange(of: model.selectedPage) { page in
            // Native keyboard focus must not stay on Overview after navigation.
            // Keep keyboard navigation available, but move its ring to the current item.
            if focusedPage != nil { focusedPage = page }
        }
        .alert(L("到点"), isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button(L("知道了"), role: .cancel) { model.errorMessage = nil }
        } message: { Text(L(model.errorMessage ?? "")) }
    }
    private var content: some View {
        VStack(spacing: 0) {
            if let message = model.banner {
                HStack(spacing: 12) {
                    Image(systemName: "bell.badge").foregroundStyle(accent)
                    Text(message).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    Button { model.banner = nil } label: { Image(systemName: "xmark") }.buttonStyle(.plain).help(L("关闭提示"))
                }.padding(14).background(surface, in: RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal, 32)
            }
            if model.selectedPage == "概览" {
                DashboardView(model: model)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if model.selectedPage != "关于" {
                            Text(L(model.selectedPage)).font(.system(size: 29, weight: .bold))
                        }
                        switch model.selectedPage {
                        case "偏好设置": SettingsView(model: model)
                        case "使用统计": StatsView(model: model)
                        default: AboutView(model: model)
                        }
                    }.frame(maxWidth: 760, alignment: .leading).padding(.horizontal, 36).padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                }.id(model.selectedPage)
            }
        }.background(ThemeBackdrop(theme: theme))
    }

    private var brand: some View {
        HStack(spacing: 10) {
            if theme == .dopamine {
                HStack(spacing: -2) {
                    ForEach(0..<2, id: \.self) { _ in
                        Capsule().fill(theme.ink).frame(width: 19, height: 25)
                            .overlay(Circle().fill(.white).frame(width: 6, height: 6).offset(x: 2, y: -4))
                    }
                }.rotationEffect(.degrees(8))
            } else {
                ClosedEyesMark().fill(.white).frame(width: 23, height: 12)
                    .frame(width: 36, height: 36).background(theme.ink, in: RoundedRectangle(cornerRadius: 10))
            }
            Text(L("到点")).font(.system(size: 22, weight: .bold, design: theme.clockDesign))
        }
    }

    private var themeMenu: some View {
        Menu {
            ForEach(AppTheme.allCases, id: \.self) { choice in
                Button { model.change(\.theme, to: choice) } label: {
                    if theme == choice { Label(choice.title, systemImage: "checkmark") }
                    else { Text(choice.title) }
                }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "paintpalette")
                Text(theme.title)
            }.font(.system(size: 13, weight: .medium)).padding(.horizontal, 12).frame(height: 34)
                .background(theme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.line).allowsHitTesting(false))
        }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
            .disabled(model.resting).help(L("切换主题"))
    }

    private var quit: some View {
        Button { NSApp.terminate(nil) } label: {
            HStack(spacing: 10) {
                Image(systemName: "power").frame(width: 36, height: 36)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(theme.base)
            .background(theme.ink, in: Circle())
            .accessibilityLabel(L("退出应用")).disabled(model.strict)
            .help(model.strict ? L("强制休息期间，请长按 %@ 5 秒紧急退出休息", model.settings.emergencyShortcut.display) : L("退出到点并停止监测（⌘Q）"))
    }

    @ViewBuilder private var pages: some View {
        nav("概览")
        nav("使用统计")
        nav("偏好设置")
        nav("关于")
    }

    private func nav(_ label: String) -> some View {
        let selected = model.selectedPage == label
        return Button { model.selectedPage = label } label: {
            Text(L(label)).font(.system(size: 14, weight: .bold)).lineLimit(1)
                .padding(.horizontal, 13).frame(height: 36).contentShape(Capsule())
        }.buttonStyle(PageButtonStyle(selected: selected, theme: theme, navigation: navigation))
            .focused($focusedPage, equals: label)
            .modifier(NavigationFocus(theme: theme, focused: focusedPage == label && !selected))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.21), value: model.selectedPage)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct NavigationFocus: ViewModifier {
    let theme: AppTheme
    let focused: Bool
    @ViewBuilder func body(content: Content) -> some View {
        let shape = Capsule()
        if #available(macOS 14, *) {
            content.focusEffectDisabled()
                .overlay {
                    if focused {
                        shape.strokeBorder(theme.ink.opacity(0.52), lineWidth: 1.5)
                            .allowsHitTesting(false)
                    }
                }
        } else {
            content.contentShape(.focusEffect, shape)
        }
    }
}

private struct PageButtonStyle: ButtonStyle {
    let selected: Bool
    let theme: AppTheme
    let navigation: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .background {
                if selected {
                    shape.fill(theme == .dopamine ? butter : theme.ink)
                        .matchedGeometryEffect(id: "page", in: navigation)
                } else { shape.fill(theme.ink.opacity(hovered ? 0.07 : 0)) }
            }
            .foregroundStyle(selected && theme == .twinDial ? Color.white : theme.ink)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.96 : 1)
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

private enum FieldSize {
    static let height: CGFloat = 42
    static let settingsWidth: CGFloat = 260
}

private struct FieldBackground: ViewModifier {
    @Environment(\.appTheme) private var theme
    var focused = false
    var hovered = false
    var invalid = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        content
            .font(.system(size: 15, weight: .medium))
            .frame(height: FieldSize.height)
            .background(theme.ink.opacity(hovered ? 0.055 : 0.032), in: shape)
            .overlay(shape.strokeBorder(invalid ? .orange : focused ? theme.accent : theme.ink.opacity(hovered ? 0.24 : 0.14),
                                        lineWidth: focused || invalid ? 1.6 : 1).allowsHitTesting(false))
            .contentShape(shape)
    }
}

private struct SettingsChoice<Value: Hashable>: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let title: String
    @Binding var value: Value
    let options: [(Value, String)]
    @ViewState private var hovered = false
    @ViewState private var menuOpen = false
    @ViewState private var keyFocused = false

    var body: some View {
        let selectedIndex = options.firstIndex { $0.0 == value } ?? 0
        let selected = options.first { $0.0 == value }?.1 ?? title
        HStack {
            Text(title)
            Spacer()
            HStack(spacing: 10) {
                Text(selected).lineLimit(1).minimumScaleFactor(0.86)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.muted)
            }
            .padding(.horizontal, 15).frame(width: FieldSize.settingsWidth)
            .modifier(FieldBackground(focused: menuOpen || keyFocused, hovered: hovered && isEnabled))
            .opacity(isEnabled ? 1 : 0.45)
            .accessibilityHidden(true)
            .overlay {
                ChoiceMenuTrigger(
                    title: title,
                    selectedTitle: selected,
                    options: options.map(\.1),
                    selectedIndex: selectedIndex,
                    isEnabled: isEnabled,
                    onOpenChange: { menuOpen = $0 },
                    onFocusChange: { keyFocused = $0 },
                    onSelect: { index in
                        guard options.indices.contains(index) else { return }
                        value = options[index].0
                    }
                )
            }
            .onHover { hovered = $0 }
        }
    }
}

/// Native NSMenu trigger keeps dropdown tracking reliable across macOS SwiftUI updates and 1Hz clock ticks.
private struct ChoiceMenuTrigger: NSViewRepresentable {
    let title: String
    let selectedTitle: String
    let options: [String]
    let selectedIndex: Int
    let isEnabled: Bool
    let onOpenChange: (Bool) -> Void
    let onFocusChange: (Bool) -> Void
    let onSelect: (Int) -> Void

    func makeNSView(context: Context) -> ChoiceTriggerButton {
        let button = ChoiceTriggerButton()
        button.isBordered = false
        button.title = ""
        button.focusRingType = .none
        button.setAccessibilityRole(.popUpButton)
        button.target = button
        button.action = #selector(ChoiceTriggerButton.openMenu)
        return button
    }

    func updateNSView(_ button: ChoiceTriggerButton, context: Context) {
        button.options = options
        button.selectedIndex = selectedIndex
        button.isEnabled = isEnabled
        button.onOpenChange = onOpenChange
        button.onFocusChange = onFocusChange
        button.onSelect = onSelect
        button.setAccessibilityLabel(title)
        button.setAccessibilityValue(selectedTitle)
    }

    final class ChoiceTriggerButton: NSButton {
        var options: [String] = []
        var selectedIndex = 0
        var onOpenChange: ((Bool) -> Void)?
        var onFocusChange: ((Bool) -> Void)?
        var onSelect: ((Int) -> Void)?

        override func draw(_ dirtyRect: NSRect) {}

        override func becomeFirstResponder() -> Bool {
            let ok = super.becomeFirstResponder()
            if ok { onFocusChange?(true) }
            return ok
        }

        override func resignFirstResponder() -> Bool {
            let ok = super.resignFirstResponder()
            if ok { onFocusChange?(false) }
            return ok
        }

        override func mouseDown(with event: NSEvent) {
            guard isEnabled else { return }
            openMenu()
        }

        @objc func openMenu() {
            guard isEnabled, !options.isEmpty else { return }
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.minimumWidth = bounds.width
            for (index, label) in options.enumerated() {
                let item = NSMenuItem(title: label, action: #selector(selectItem(_:)), keyEquivalent: "")
                item.target = self
                item.tag = index
                item.state = index == selectedIndex ? .on : .off
                menu.addItem(item)
            }
            onOpenChange?(true)
            let origin = NSPoint(x: 0, y: isFlipped ? bounds.height + 4 : -4)
            menu.popUp(positioning: nil, at: origin, in: self)
            onOpenChange?(false)
        }

        @objc private func selectItem(_ sender: NSMenuItem) {
            onSelect?(sender.tag)
        }
    }
}

struct TimingPopover: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    private typealias DurationKey = WritableKeyPath<RestCore.Settings, Double>
    @ViewState private var invalidFields = Set<DurationKey>()
    @ViewState private var drafts: [DurationKey: Double] = [:]
    private func focusField(_ title: String, _ key: DurationKey, _ range: ClosedRange<Double>) -> some View {
        TimeInput(title: title, value: model.binding(key), range: range) { minutes in
            drafts[key] = minutes
            if minutes == nil { invalidFields.insert(key) } else { invalidFields.remove(key) }
        }
    }
    private var configuring: Bool { model.settings.mode == .pomodoro && model.engine.paused }
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(configuring ? L("番茄专注") : L("调整时长")).font(.system(size: 18, weight: .semibold))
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
                focusField(L("专注"), \.focusMinutes, 1...240)
                focusField(L("短休息"), \.shortRestMinutes, 1...60)
                focusField(L("长休息"), \.longRestMinutes, 1...120)
                Stepper(L("每 %@ 个番茄长休息", model.settings.longRestEvery), value: model.binding(\.longRestEvery), in: 2...12).frame(minHeight: FieldSize.height)
            }
            Divider()
            if configuring {
                HStack {
                    Text(model.engine.preparingFocus ? L("设好时长后再开始。") : L("修改时长会重新开始本轮计时。"))
                        .font(.callout).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(model.engine.preparingFocus ? L("开始专注") : L("继续专注")) {
                        // A popover can close before the last text field loses focus.
                        for (key, minutes) in drafts { model.change(key, to: minutes) }
                        dismiss()
                        model.startFocus()
                    }.buttonStyle(.borderedProminent).disabled(!invalidFields.isEmpty)
                }
            } else {
                Text(model.settingsFeedback ?? L("修改时长会重新开始本轮计时。"))
                    .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }.font(.system(size: 15)).controlSize(.large).padding(22).background(surface).frame(width: 352).disabled(model.resting).preferredColorScheme(theme.scheme).foregroundStyle(theme.ink).tint(accent).environment(\.appTheme, theme)
    }
}

struct DNDPopover: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    private var surface: Color { theme.surface }
    @ViewState private var draft = "30"
    @FocusState private var focused: Bool
    private var minutes: Double? {
        guard let value = Int(draft.trimmingCharacters(in: .whitespaces)), (1...480).contains(value) else { return nil }
        return Double(value)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("暂勿打扰")).font(.system(size: 18, weight: .semibold))
            Text(L("暂停提醒，继续计时。"))
                .font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(L("30 分钟")) { model.dnd(30) }
                Button(L("60 分钟")) { model.dnd(60) }
            }
            HStack {
                Text(L("自定义"))
                TextField(L("分钟"), text: $draft).textFieldStyle(.plain).focused($focused)
                    .multilineTextAlignment(.center).monospacedDigit().frame(width: 84)
                    .modifier(FieldBackground(focused: focused, invalid: minutes == nil))
                    .onTapGesture { focused = true }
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
        }.font(.system(size: 15)).controlSize(.large).padding(22).background(surface).frame(width: 352).disabled(model.resting || !model.started).preferredColorScheme(theme.scheme).foregroundStyle(theme.ink).tint(accent).environment(\.appTheme, theme)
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
    var fieldWidth: CGFloat = 148
    var onEdit: ((Double?) -> Void)? = nil
    @ViewState private var draft = ""
    @ViewState private var invalid = false
    @FocusState private var focused: Bool
    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 10) {
                Text(title)
                Spacer(minLength: 6)
                HStack(spacing: 10) {
                    TextField(title, text: $draft)
                        .textFieldStyle(.plain).monospacedDigit()
                        .focused($focused).onSubmit { commit(); focused = false }
                        .frame(height: FieldSize.height).contentShape(Rectangle())
                        .onTapGesture { focused = true }
                        .accessibilityLabel(L("%@，单位%@", title, unit))
                    Text(unit).font(.system(size: 14)).foregroundStyle(theme.muted)
                    Divider().frame(height: 22)
                    Stepper(title, onIncrement: { adjust(step) }, onDecrement: { adjust(-step) })
                        .labelsHidden().controlSize(.large)
                        .scaleEffect(1.25).frame(width: 24, height: 32)
                }.padding(.leading, 15).padding(.trailing, 10).frame(width: fieldWidth)
                    .modifier(FieldBackground(focused: focused, invalid: invalid))
            }
            if invalid {
                Text(L("请输入 %@–%@ 的整数", Int(range.lowerBound), Int(range.upperBound)))
                    .font(.system(size: 13)).foregroundStyle(.orange)
            }
        }
        .onAppear { draft = String(Int(value)) }
        .onChange(of: draft) { text in
            guard let onEdit else { return }
            let number = Int(text.trimmingCharacters(in: .whitespaces)).map { Double($0) }
            invalid = !(number.map(range.contains) ?? false)
            onEdit(invalid ? nil : number)
        }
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
        VStack(alignment: .leading, spacing: 30) {
            settingsGroup(L("外观主题"), icon: "paintpalette") {
                ThemePicker(model: model)
            }
            settingsGroup(L("计时与提醒"), icon: "timer") {
                SettingsChoice(title: L("计时方式"), value: model.binding(\.tracking),
                               options: [(.automatic, L("自动监测")), (.continuous, L("学习 / 视频：持续计时"))])
                .help(L("自动监测：无操作满 2 分钟后扣除空闲；持续计时：清醒且未锁屏时累计。"))
                TimeInput(title: L("提前提醒"), value: model.binding(\.warningSeconds), range: 10...120, unit: L("秒"), step: 10, fieldWidth: FieldSize.settingsWidth)
                HStack {
                    Text(L("播放提醒声音"))
                    Spacer()
                    Toggle(L("播放提醒声音"), isOn: model.binding(\.soundEnabled)).labelsHidden()
                }.frame(minHeight: FieldSize.height)
                SettingsChoice(title: L("休息方式"), value: model.binding(\.reminderStyle),
                               options: [(.strict, L("强制休息")), (.flexible, L("可跳过休息")), (.soundOnly, L("仅提醒"))])
                .help(L("仅提醒会保留休息倒计时并推进番茄轮次，但不遮挡桌面。完成计时不代表已离开屏幕。"))
            }
            settingsGroup(L("通知状态"), icon: "bell") {
                NotificationSettingsView(model: model)
            }
            settingsGroup(L("休息画面"), icon: "rectangle.inset.filled") {
                SettingsChoice(title: L("休息背景"), value: model.binding(\.background),
                               options: [(.theme, L("跟随主题")), (.forest, L("山间绿意")), (.dusk, L("暮色远山")), (.plain, L("安静纯色"))]
                                    + (model.customImage == nil ? [] : [(.custom, L("我的壁纸"))]))
                HStack {
                    Button(L("选择本地图片…")) { model.chooseImage() }
                    Button(L("预览休息画面")) { model.previewBreak?() }
                    Spacer()
                }
            }
            settingsGroup(L("紧急退出快捷键"), icon: "keyboard") {
                let controls = HStack {
                    ShortcutRecorder(model: model).frame(width: 200, height: FieldSize.height)
                        .help(L("检查常用系统组合及当前全局占用；部分应用内部快捷键无法检测，建议选择少用组合。"))
                    Button(L("恢复默认")) { model.setEmergencyShortcut(.defaultShortcut) }
                }
                let practice = Button(L("安全练习退出快捷键")) { model.showingWelcome = true }
                ViewThatFits(in: .horizontal) {
                    HStack { controls; Spacer(minLength: 16); practice }
                    VStack(alignment: .leading, spacing: 12) { controls; practice }
                }
                Text(L("长按 %@ 5 秒，松开任一键取消。", model.settings.emergencyShortcut.display))
                    .font(.system(size: 13)).foregroundStyle(theme.muted)
                if let message = model.shortcutFeedback {
                    Label(message, systemImage: model.shortcutHasConflict ? "exclamationmark.triangle" : "checkmark.circle")
                        .font(.caption).foregroundStyle(model.shortcutHasConflict ? .orange : accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            settingsGroup(L("桌面与启动"), icon: "macwindow") {
                HStack {
                    Text(L("显示可拖动的悬浮倒计时"))
                    Spacer()
                    Toggle(L("显示可拖动的悬浮倒计时"), isOn: model.binding(\.floatingClock)).labelsHidden()
                }
                HStack {
                    Text(L("登录后自动启动"))
                    Spacer()
                    Toggle(L("登录后自动启动"), isOn: Binding(get: { model.loginEnabled }, set: { model.setLogin($0) })).labelsHidden()
                }
                    .disabled(model.isDemo)
                if model.loginNeedsApproval {
                    Text(L("请在系统设置 → 通用 → 登录项中允许到点运行。"))
                        .font(.caption).foregroundStyle(.orange)
                }
            }
        }.font(.system(size: 15)).controlSize(.large).toggleStyle(.switch).disabled(model.resting)
    }
    private func settingsGroup<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 9) {
                Image(systemName: icon).foregroundStyle(accent)
                Text(title)
            }.font(.system(size: 18, weight: .semibold)).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 20) {
                content()
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                .background(surface.opacity(0.94), in: RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: theme.panelRadius, style: .continuous).strokeBorder(theme.ink.opacity(0.07)).allowsHitTesting(false))
        }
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
                Text(L("近 7 天")).font(.system(size: 17, weight: .semibold))
                    .help(L("过去 7 天 · 仅记录到点运行期间的数据"))
                Spacer()
                Button(L("导出 CSV")) { model.exportStats() }
            }
            HStack(spacing: 12) {
                Metric(title: L("使用时长"), value: AppModel.duration(days.reduce(0) { $0 + $1.stats.usageSeconds }), icon: "desktopcomputer")
                Metric(title: L("休息次数"), value: L("%@ 次", days.reduce(0) { $0 + $1.stats.breaksCompleted + $1.stats.naturalBreaks }), icon: "leaf.fill")
                Metric(title: L("完成番茄"), value: L("%@ 个", days.reduce(0) { $0 + $1.stats.pomodoros }), icon: "timer")
            }
            VStack(alignment: .leading, spacing: 20) {
                Text(L("每日使用时长（分钟）")).font(.headline)
                Chart(days, id: \.date) { day in
                    BarMark(x: .value(L("日期"), day.date, unit: .day), y: .value(L("分钟"), day.stats.usageSeconds / 60))
                        .foregroundStyle(accent.gradient).cornerRadius(6)
                }.chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.day()) } }
                    .chartYScale(domain: 0...max(60, (days.map { $0.stats.usageSeconds / 60 }.max() ?? 0) * 1.1))
                    .frame(height: 200)
                    .overlay {
                        if days.allSatisfy({ $0.stats.usageSeconds == 0 }) {
                            Text(L("暂无使用记录"))
                                .font(.caption).foregroundStyle(theme.muted)
                        }
                    }
            }.padding(20).background(surface, in: RoundedRectangle(cornerRadius: 12))
            VStack(spacing: 0) {
                row([L("日期"), L("使用时长"), L("完成休息"), L("自然休息"), L("紧急退出")])
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(theme.muted)
                ForEach(days.reversed(), id: \.date) { day in
                    Divider()
                    row([day.date.formatted(.dateTime.month().day().locale(L10n.locale)),
                         AppModel.duration(day.stats.usageSeconds), String(day.stats.breaksCompleted),
                         String(day.stats.naturalBreaks), String(day.stats.emergencyExits)])
                }
            }.padding(.horizontal, 20).background(surface, in: RoundedRectangle(cornerRadius: theme.panelRadius))
                .help(L("完成休息包含仅提醒模式的计时。自然休息单独统计。"))
        }
    }

    private func row(_ values: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(values.indices, id: \.self) { i in
                Text(values[i]).monospacedDigit().frame(maxWidth: .infinity, alignment: i == 0 ? .leading : .trailing)
            }
        }.padding(.vertical, 14)
    }
}

struct AboutView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSImage(named: NSImage.applicationIconName) ?? ClosedEyesGeometry.menuImage())
                .resizable().frame(width: 108, height: 108).accessibilityLabel(L("到点 · 闭目图标"))
            Text(L("到点")).font(.system(size: 32, weight: .bold))
            Text(L("%@ · 本地预览版", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.18"))
                .foregroundStyle(theme.muted)
            VStack(alignment: .leading, spacing: 18) {
                Label(L("仅存本机 · 无需联网"), systemImage: "lock.shield")
                    .help(L("完全本地运行。没有账号、广告、遥测或网络请求；不读取屏幕内容，也不保存键盘输入。"))
                Divider()
                Label(L("长按 %@ 5 秒，松开任一键取消。", model.settings.emergencyShortcut.display), systemImage: "escape")
                    .help(L("强制休息是自律辅助，不是系统安全锁。它限制日常应用切换，无法防止系统强制退出或重启。"))
            }.padding(22).frame(maxWidth: 450).background(theme.surface, in: RoundedRectangle(cornerRadius: 18))
                .padding(.vertical, 16)
            Button(L("打开本地数据文件夹")) {
                try? FileManager.default.createDirectory(at: model.dataDirectory, withIntermediateDirectories: true)
                NSWorkspace.shared.open(model.dataDirectory)
            }
            Text("MIT License · © 2026 RestPanel contributors").font(.system(size: 12)).foregroundStyle(theme.muted)
        }.frame(maxWidth: .infinity).padding(.top, 36)
    }
}

struct Metric: View {
    @Environment(\.appTheme) private var theme
    let title: String
    let value: String
    let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(icon == "timer" ? theme == .twinDial ? theme.accent : rgb(0xD44762) : icon == "leaf.fill" ? theme.secondaryAccent : theme.accent)
                Text(title).foregroundStyle(theme.muted)
            }.font(.system(size: 14, weight: .medium))
            Text(value).font(.system(size: 27, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.63)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 16))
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
            GeometryReader { proxy in
                let scale = min(1.5, min(proxy.size.width / 850, proxy.size.height / 610))
                VStack(spacing: 0) {
                    HStack {
                        if model.engine.rest?.longRest == true { Text(L("长休息")) }
                        Spacer()
                        if preview {
                            Button(L("关闭预览")) { closePreview?() }.buttonStyle(.bordered).controlSize(.large)
                        }
                    }.frame(height: 40)
                    Spacer()
                    ClosedEyesMark().fill(restInk).frame(width: 62 * scale, height: 20 * scale)
                        .padding(.bottom, 24 * scale).accessibilityHidden(true)
                    Text(L("让眼睛歇一会儿")).font(.system(size: 33 * scale, weight: .semibold))
                    Text(L("看看远处，放松肩膀，喝一口水。")).font(.system(size: max(15, 17 * scale)))
                        .foregroundStyle(restInk.opacity(0.76)).padding(.top, 12 * scale)
                    if model.settings.background == .theme && theme == .twinDial {
                        TwinDial(seconds: preview ? model.engine.currentRestSeconds : model.engine.remaining(at: model.now),
                                 total: model.engine.rest?.duration ?? model.engine.currentRestSeconds)
                            .frame(height: min(proxy.size.height * 0.45, scale * 292))
                            .padding(.vertical, 16 * scale).padding(.horizontal, -28)
                    } else {
                        Text(preview ? AppModel.time(model.engine.currentRestSeconds) : model.remainingText)
                            .font(.system(size: 105 * scale, weight: .regular, design: theme.clockDesign))
                            .monospacedDigit().padding(.vertical, 22 * scale)
                    }
                    if let banner = model.banner, model.resting { Text(banner).font(.callout) }
                    if !preview && !model.strict {
                        Button(L("跳过本次休息")) { model.skip() }.buttonStyle(.bordered).controlSize(.large)
                    }
                    Spacer()
                    if model.strict || (preview && model.settings.reminderStyle == .strict) {
                        VStack(spacing: 10) {
                            if model.emergencyProgress > 0 && !preview {
                                ProgressView(value: model.emergencyProgress).tint(restInk).frame(width: 220)
                                Text(L("继续按住 · %@ 秒后紧急退出", max(0, Int(ceil(5 * (1 - model.emergencyProgress))))))
                            } else {
                                Text(L("紧急情况：长按 %@ 5 秒退出", model.settings.emergencyShortcut.display))
                            }
                        }.font(.system(size: 14, weight: .medium)).frame(minHeight: 42)
                    }
                }.padding(28).frame(width: proxy.size.width, height: proxy.size.height)
            }
        }.foregroundStyle(restInk).preferredColorScheme(model.settings.background == .theme ? theme.scheme : .dark).tint(accent).environment(\.appTheme, theme)
    }
}

struct FloatingClockView: View {
    @ObservedObject var model: AppModel
    private var theme: AppTheme { model.settings.theme }
    private var accent: Color { theme.accent }
    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
            Image(systemName: model.resting ? "leaf" : "timer").foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.remainingText).font(.system(size: 26, weight: theme.clockWeight, design: theme.clockDesign)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Text(model.statusText).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.78).foregroundStyle(theme.muted)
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
