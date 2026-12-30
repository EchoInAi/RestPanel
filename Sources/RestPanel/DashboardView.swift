import SwiftUI
import RestCore

struct DashboardView: View {
    @ObservedObject var model: AppModel
    @Environment(\.appTheme) private var theme
    @ViewState private var showingTiming = false
    @ViewState private var configuringFocus = false
    @ViewState private var showingDND = false
    @Namespace private var modeSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var dndActive: Bool { model.engine.isDND(at: model.now) }
    private var fraction: Double {
        let total = model.engine.rest?.duration ?? model.settings.workSeconds
        return min(1, max(0, model.engine.remaining(at: model.now) / max(total, 1)))
    }

    private var status: String {
        if let until = model.engine.dndUntil, dndActive && !model.resting && !model.engine.paused {
            return L("勿扰剩余 %@", AppModel.time(until.timeIntervalSince(model.now)))
        }
        return model.statusText
    }

    var body: some View {
        GeometryReader { g in
            switch theme {
            case .dopamine: studio(g.size)
            case .twinDial: dial(g.size)
            }
        }
    }

    private var tools: some View {
        HStack {
            HStack(spacing: 3) {
                modeButton(.interval, title: L("周期休息"))
                modeButton(.pomodoro, title: L("番茄专注"))
            }.padding(3).background(theme.ink.opacity(0.055), in: Capsule())
                .disabled(model.resting).accessibilityElement(children: .contain).accessibilityLabel(L("工作模式"))
                .popover(isPresented: $configuringFocus, arrowEdge: .bottom) { TimingPopover(model: model) }
            Spacer()
            TrackingModeMenu(model: model).fixedSize()
                .padding(.horizontal, 10).frame(height: 36)
                .background(theme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.line).allowsHitTesting(false))
        }
    }

    private func studio(_ size: CGSize) -> some View {
        let small = size.height < 532
        let inset: CGFloat = size.width < 920 ? 32 : 48
        return VStack(spacing: 14) {
            VStack(spacing: 0) {
                tools
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: small ? 9 : 15) {
                        Text(status).font(.system(size: 22, weight: .bold, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.65)
                        clock(size: min(small ? 96 : 124, size.width * 0.125))
                        progressLine
                        duration
                        controls.padding(.top, small ? 0 : 9)
                    }.frame(width: min(490, size.width * 0.45), alignment: .leading)
                    Spacer(minLength: 0)
                    PebbleFriends(asleep: model.engine.paused || model.resting)
                        .frame(maxWidth: 480, maxHeight: 440)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.top, small ? 8 : 18)
            }.padding(.horizontal, inset).padding(.top, small ? 16 : 26).padding(.bottom, small ? 14 : 23)
                .background(rgb(0xFFFDFB), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
            HStack(spacing: 14) {
                ForEach(0..<3, id: \.self) { i in
                    statsButton {
                        HStack(spacing: 14) {
                            Pebble(kind: [.drop, .cloud, .flower][i], color: [sky, mint, blush][i], asleep: i == 1)
                                .frame(width: small ? 46 : 60, height: small ? 46 : 58)
                                .rotationEffect(.degrees(i == 1 ? 10 : -10))
                            VStack(alignment: .leading, spacing: 5) {
                                metricName(i)
                                metricValue(i)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold))
                                .frame(width: 26, height: 26).background(butter, in: Circle())
                        }.padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(rgb(0xFFFDFB), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                }
            }.frame(height: small ? 86 : 114)
        }.padding(.horizontal, 20).padding(.bottom, 20)
    }

    private func dial(_ size: CGSize) -> some View {
        let compact = size.height < 560
        let clockSeconds = model.engine.remaining(at: model.now)
        return VStack(spacing: 0) {
            tools.overlay {
                VStack(spacing: 0) {
                    Text(status).font(.system(size: compact ? 22 : 26, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    duration
                }.frame(maxWidth: size.width * 0.35)
            }.padding(.horizontal, 32).padding(.vertical, compact ? 12 : 22)
            TwinDial(seconds: clockSeconds, total: model.engine.rest?.duration ?? model.settings.workSeconds)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 24).padding(.top, compact ? 9 : 14)
                .padding(.bottom, compact ? 24 : 36)
            controls.frame(maxWidth: 582)
            HStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { i in
                    if i != 0 { Divider().frame(height: 20) }
                    statsButton {
                        HStack(spacing: 10) {
                            metricName(i)
                            metricValue(i)
                        }.frame(maxWidth: .infinity, minHeight: 36)
                    }
                }
            }.frame(maxWidth: 690).padding(.top, compact ? 5 : 14)
        }.padding(.bottom, compact ? 8 : 16)
    }

    private func statsButton<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Button { model.selectedPage = "使用统计" } label: { content().contentShape(Rectangle()) }
            .buttonStyle(InteractiveTileStyle()).help(L("查看统计"))
    }
    private func metricName(_ index: Int) -> some View {
        Text([L("今日使用"), L("今日休息"), L("今日番茄")][index])
            .font(.system(size: 14, weight: .medium)).foregroundStyle(theme.muted)
            .lineLimit(1).minimumScaleFactor(0.77)
    }
    private func metricValue(_ index: Int) -> some View {
        let today = model.today
        let values = [AppModel.duration(today.usageSeconds), L("%@ 次", today.breaksCompleted + today.naturalBreaks), L("%@ 个", today.pomodoros)]
        return Text(values[index]).font(.system(size: theme == .twinDial ? 17 : 23, weight: .semibold, design: theme.clockDesign))
            .lineLimit(1).minimumScaleFactor(0.60)
    }

    private func clock(size: CGFloat) -> some View {
        Text(model.remainingText)
            .font(.system(size: size, weight: theme.clockWeight, design: theme.clockDesign))
            .monospacedDigit().tracking(-size * 0.045).lineLimit(1).minimumScaleFactor(0.55)
            .foregroundStyle(theme.ink)
    }

    private var progressLine: some View {
        GeometryReader { g in
            let width = g.size.width * fraction
            ZStack(alignment: .leading) {
                Capsule().fill(theme.ink.opacity(0.10)).frame(height: g.size.height)
                Capsule().fill(theme == .dopamine ? butter : theme.accent).frame(width: width, height: g.size.height)
                if theme == .dopamine {
                    Circle().fill(theme.ink).frame(width: 13, height: 13).offset(x: max(0, width - 13))
                }
            }.frame(height: g.size.height)
        }.frame(height: theme == .dopamine ? 6 : 4)
    }

    @ViewBuilder private var duration: some View {
        if model.resting {
            Image(systemName: "leaf.fill").foregroundStyle(theme.secondaryAccent).frame(height: 28)
        } else {
            durationButton
        }
    }

    private func modeButton(_ mode: WorkMode, title: String) -> some View {
        let selected = model.settings.mode == mode
        return Button {
            guard !model.resting, !selected else { return }
            showingDND = false
            model.change(\.mode, to: mode)
            showingTiming = false
            configuringFocus = mode == .pomodoro
        } label: {
            Text(title).font(.system(size: 14, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? theme.ink : theme.muted)
                .frame(width: 110, height: 32)
                .background {
                    if selected {
                        Capsule()
                            .fill(theme == .dopamine ? butter : theme.surface)
                            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                            .matchedGeometryEffect(id: "mode", in: modeSelection)
                    }
                }.contentShape(Capsule())
        }.buttonStyle(InteractiveTileStyle(segment: true))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.20), value: model.settings.mode)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var durationButton: some View {
        Button { showingDND = false; showingTiming.toggle() } label: {
            HStack(spacing: 6) {
                Text(L("%@ %@ 分钟 · %@ %@ 分钟", model.settings.mode == .interval ? L("工作") : L("专注"),
                       Int(model.settings.workSeconds / 60), model.settings.mode == .interval ? L("休息") : L("短休息"),
                       Int(model.settings.basicRestSeconds / 60)))
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
            }.font(.system(size: 14, weight: .medium)).foregroundStyle(theme.muted)
                .lineLimit(1).minimumScaleFactor(0.72).padding(.vertical, 6).contentShape(Rectangle())
        }.buttonStyle(.plain).help(L("调整时长")).disabled(model.resting)
            .popover(isPresented: $showingTiming, arrowEdge: .bottom) { TimingPopover(model: model) }
    }

    private var actionIcon: some View {
        Image(systemName: model.reminderRest ? "forward.end.fill" : (!model.started || model.engine.paused ? "play.fill" : "pause.fill"))
    }
    private var actionTitle: String {
        if model.reminderRest { return L("跳过本次休息") }
        if model.engine.preparingFocus { return L("开始专注") }
        if !model.started { return L("开始自动监测") }
        if model.settings.mode == .pomodoro && model.engine.paused { return L("继续专注") }
        return model.engine.paused ? L("继续计时") : L("暂停计时")
    }
    private var controls: some View {
        HStack(spacing: 16) {
            Button { showingTiming = false; showingDND.toggle() } label: {
                Image(systemName: dndActive ? "moon.fill" : "moon")
                    .foregroundStyle(dndActive ? theme.secondaryAccent : theme.ink)
                    .frame(width: 48, height: 48)
            }.buttonStyle(ClockButtonStyle(theme: theme))
                .accessibilityLabel(L("暂勿打扰")).help(dndActive ? L("勿扰中") : L("暂勿打扰"))
                .disabled(!model.started || model.resting)
                .popover(isPresented: $showingDND, arrowEdge: .bottom) { DNDPopover(model: model) }
            Button {
                if model.reminderRest { model.skip() }
                else if model.engine.preparingFocus { model.startFocus() }
                else if model.started { model.pause() }
                else { model.begin() }
            } label: {
                HStack(spacing: 9) {
                    Text(actionTitle)
                    if theme == .twinDial {
                        Spacer()
                        if model.engine.paused || !model.started {
                            Image(systemName: "arrow.right").font(.system(size: 22, weight: .bold))
                        } else { actionIcon }
                    } else {
                        actionIcon.font(.system(size: 13, weight: .bold)).foregroundStyle(theme.ink)
                            .frame(width: 32, height: 32).background(butter, in: Circle())
                    }
                }.font(.system(size: 16, weight: .semibold))
                    .padding(.leading, theme == .dopamine ? 24 : 18).padding(.trailing, theme == .dopamine ? 6 : 18)
                    .frame(minWidth: theme == .dopamine ? 0 : 148, minHeight: theme == .dopamine ? 50 : 58)
            }.buttonStyle(ClockButtonStyle(theme: theme, primary: true)).disabled(model.blockingRest)
            Button { model.restart() } label: {
                Image(systemName: "arrow.counterclockwise").frame(width: 48, height: 48)
            }.buttonStyle(ClockButtonStyle(theme: theme))
                .accessibilityLabel(L("重新开始本轮")).help(L("重新开始本轮")).disabled(!model.started || model.resting)
        }
    }

}
private struct InteractiveTileStyle: ButtonStyle {
    var segment = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        let active = enabled && hovered
        return configuration.label
            .background(Color.primary.opacity(segment && active ? 0.055 : 0), in: Capsule())
            .shadow(color: .black.opacity(active && !segment ? 0.10 : 0), radius: 8, y: 4)
            .offset(y: !reduceMotion && active && !segment && !configuration.isPressed ? -3 : 0)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.975 : 1)
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: active)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
    }
}
private struct ClockButtonStyle: ButtonStyle {
    let theme: AppTheme
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 18, weight: .medium))
            .foregroundStyle(primary ? Color.white : theme.ink)
            .background {
                if theme == .twinDial {
                    if primary {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(theme.accent.opacity(hovered ? 0.90 : 1))
                    } else {
                        Circle().fill(theme.ink.opacity(hovered ? 0.12 : 0.06))
                    }
                } else {
                    Capsule().fill(primary ? theme.ink : theme.surface)
                        .overlay(Capsule().strokeBorder(theme.ink.opacity(hovered ? 0.35 : 0.10)))
                        .shadow(color: .black.opacity(primary ? 0.11 : 0.05), radius: 6, y: 3)
                }
            }
            .contentShape(Rectangle()).scaleEffect(!reduceMotion && configuration.isPressed ? 0.96 : 1)
            .opacity(enabled ? 1 : 0.44).onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
