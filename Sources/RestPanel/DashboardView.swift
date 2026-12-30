import SwiftUI
import RestCore

struct DashboardView: View {
    @ObservedObject var model: AppModel
    @Environment(\.appTheme) private var theme
    @State private var showingTiming = false
    @State private var showingDND = false
    private var dndActive: Bool { model.engine.isDND(at: model.now) }
    private var fraction: Double {
        let total = model.engine.rest?.duration ?? model.settings.workSeconds
        return min(1, max(0, model.engine.remaining(at: model.now) / max(total, 1)))
    }

    var body: some View {
        GeometryReader { proxy in
            let diameter = min(440, min(proxy.size.width * 0.60, max(252, proxy.size.height - 316)))
            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 2) {
                        modeButton(.interval, title: L("周期休息"))
                        modeButton(.pomodoro, title: L("番茄专注"))
                    }.padding(3).background(theme.ink.opacity(0.065), in: Capsule())
                        .disabled(model.resting).accessibilityElement(children: .contain)
                        .accessibilityLabel(L("工作模式"))
                    Spacer()
                    TrackingModeMenu(model: model).fixedSize()
                        .padding(.horizontal, 10).frame(height: 34)
                        .background(theme.surface.opacity(0.78), in: Capsule())
                        .overlay(Capsule().strokeBorder(theme.ink.opacity(0.08)))
                }
                Spacer(minLength: 26)
                ZStack {
                    CountdownDial(fraction: fraction, theme: theme, paused: model.engine.paused)
                    VStack(spacing: diameter * 0.025) {
                        Text(model.statusText)
                            .font(.system(size: 15, weight: .medium)).foregroundStyle(theme.muted)
                            .lineLimit(1).minimumScaleFactor(0.76)
                        Text(model.remainingText)
                            .font(.system(size: diameter * 0.236, weight: theme.clockWeight, design: theme.clockDesign))
                            .tracking(-diameter * 0.005).monospacedDigit().lineLimit(1).minimumScaleFactor(0.62)
                        if model.resting {
                            Image(systemName: "leaf.fill").foregroundStyle(theme.secondaryAccent).frame(height: 28)
                        } else {
                            durationButton
                        }
                    }.frame(width: diameter * 0.73)
                }.frame(width: diameter, height: diameter)
                controls.padding(.top, 30)
                ZStack {
                    if let until = model.engine.dndUntil, dndActive {
                        HStack(spacing: 10) {
                            Text(L("勿扰剩余 %@", AppModel.time(until.timeIntervalSince(model.now)))).monospacedDigit()
                            Button(L("结束")) { model.dnd(nil) }.buttonStyle(.plain).foregroundStyle(theme.accent)
                        }
                    } else if let message = model.settingsFeedback {
                        Text(message)
                    }
                }.font(.system(size: 13)).foregroundStyle(theme.muted).frame(height: 32)
                Spacer(minLength: 0)
                summary
            }.padding(.horizontal, 34).padding(.top, model.banner == nil ? 40 : 14).padding(.bottom, 26)
        }
    }

    private func modeButton(_ mode: WorkMode, title: String) -> some View {
        let selected = model.settings.mode == mode
        return Button { model.change(\.mode, to: mode) } label: {
            Text(title).font(.system(size: 14, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? theme.ink : theme.muted)
                .frame(width: 110, height: 32)
                .background {
                    if selected {
                        Capsule().fill(theme.surface).shadow(color: .black.opacity(0.10), radius: 2, y: 1)
                    }
                }.contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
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

    private var controls: some View {
        HStack(spacing: 16) {
            Button { showingTiming = false; showingDND.toggle() } label: {
                Image(systemName: dndActive ? "moon.fill" : "moon")
                    .foregroundStyle(dndActive ? theme.accent : theme.ink)
                    .frame(width: 48, height: 48)
            }.buttonStyle(ClockButtonStyle(theme: theme))
                .accessibilityLabel(L("暂勿打扰")).help(dndActive ? L("勿扰中") : L("暂勿打扰"))
                .disabled(!model.started || model.resting)
                .popover(isPresented: $showingDND, arrowEdge: .bottom) { DNDPopover(model: model) }
            Button {
                if model.reminderRest { model.skip() }
                else if model.started { model.pause() }
                else { model.begin() }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: model.reminderRest ? "forward.end.fill" : (!model.started || model.engine.paused ? "play.fill" : "pause.fill"))
                    Text(model.reminderRest ? L("跳过本次休息") : !model.started ? L("开始自动监测") : model.engine.paused ? L("继续计时") : L("暂停计时"))
                }.font(.system(size: 16, weight: .semibold)).padding(.horizontal, 28).frame(minWidth: 162, minHeight: 50)
            }.buttonStyle(ClockButtonStyle(theme: theme, primary: true)).disabled(model.blockingRest)
            Button { model.restart() } label: {
                Image(systemName: "arrow.counterclockwise").frame(width: 48, height: 48)
            }.buttonStyle(ClockButtonStyle(theme: theme))
                .accessibilityLabel(L("重新开始本轮")).help(L("重新开始本轮")).disabled(!model.started || model.resting)
        }
    }

    private var summary: some View {
        Button { model.selectedPage = "使用统计" } label: {
            HStack(spacing: 12) {
                Image(systemName: "desktopcomputer").foregroundStyle(theme.accent)
                Text(L("今日使用")).foregroundStyle(theme.muted)
                Text(AppModel.duration(model.today.usageSeconds)).fontWeight(.semibold)
                Spacer()
                Image(systemName: "leaf.fill").foregroundStyle(theme.secondaryAccent)
                Text(L("今日休息")).foregroundStyle(theme.muted)
                Text(L("%@ 次", model.today.breaksCompleted + model.today.naturalBreaks)).fontWeight(.semibold)
                Spacer()
                Text(L("查看统计")).foregroundStyle(theme.muted)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.muted)
            }.lineLimit(1).minimumScaleFactor(0.85).frame(height: 44)
                .padding(.top, 12).overlay(alignment: .top) { Rectangle().fill(theme.ink.opacity(0.10)).frame(height: 1) }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(L("查看统计"))
    }
}

private struct ClockButtonStyle: ButtonStyle {
    let theme: AppTheme
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 18, weight: .medium))
            .foregroundStyle(primary ? theme.base : theme.ink)
            .background(primary ? theme.ink : theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.ink.opacity(hovered ? 0.22 : 0.08)))
            .shadow(color: .black.opacity(primary ? 0.11 : 0.05), radius: 6, y: 3)
            .contentShape(Capsule()).scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(enabled ? 1 : 0.44).onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct CountdownDial: View {
    let fraction: Double
    let theme: AppTheme
    let paused: Bool
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            let line = size * 0.036
            let color = AngularGradient(colors: theme.spectrum, center: .center)
            ZStack {
                Circle().fill(theme.surface.opacity(0.65))
                Circle().stroke(theme.ink.opacity(0.065), lineWidth: line)
                Circle().trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90)).opacity(paused ? 0.46 : 1)
                    .shadow(color: theme.accent.opacity(0.09), radius: 9, y: 4)
                Canvas { context, bounds in
                    context.translateBy(x: bounds.width / 2, y: bounds.height / 2)
                    for index in 0..<60 {
                        let major = index.isMultiple(of: 5)
                        let start = -size * 0.44
                        var tick = Path()
                        tick.move(to: CGPoint(x: 0, y: start))
                        tick.addLine(to: CGPoint(x: 0, y: start + size * (major ? 0.023 : 0.011)))
                        context.stroke(tick, with: .color(theme.ink.opacity(major ? 0.32 : 0.16)),
                                       style: StrokeStyle(lineWidth: major ? 1.8 : 1, lineCap: .round))
                        context.rotate(by: .degrees(6))
                    }
                }
                Circle().fill(.white).frame(width: line * 0.66, height: line * 0.66)
                    .shadow(color: .black.opacity(0.22), radius: 2)
                    .offset(y: -(size - line) / 2).rotationEffect(.degrees(fraction * 360))
            }.padding(line / 2)
        }.accessibilityHidden(true)
    }
}
