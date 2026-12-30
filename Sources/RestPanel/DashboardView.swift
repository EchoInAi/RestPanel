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
            case .midnight: night(g.size)
            case .paper: desk(g.size)
            }
        }
    }

    private var tools: some View {
        HStack {
            HStack(spacing: 3) {
                modeButton(.interval, title: L("周期休息"))
                modeButton(.pomodoro, title: L("番茄专注"))
            }.padding(3).background(theme == .midnight ? rgb(0x10162D) : theme.ink.opacity(0.055), in: Capsule())
                .disabled(model.resting).accessibilityElement(children: .contain).accessibilityLabel(L("工作模式"))
            Spacer()
            TrackingModeMenu(model: model).fixedSize()
                .padding(.horizontal, 10).frame(height: 36)
                .background(theme == .midnight ? rgb(0x10162D) : theme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.line))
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

    private func night(_ size: CGSize) -> some View {
        let compact = size.width < 758
        let d = min(386, size.width * 0.47, size.height - 251)
        return VStack(spacing: 20) {
            tools
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    Spacer(minLength: 12)
                    ZStack {
                        Orbit(fraction: fraction)
                        VStack(spacing: 12) {
                            Text(status).font(.system(size: 15, weight: .medium)).foregroundStyle(theme.muted)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            clock(size: d * 0.23)
                            duration
                        }.frame(width: d * 0.76)
                    }.frame(width: d, height: d)
                    Spacer(minLength: 18)
                    controls
                    Spacer(minLength: 26)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        ZStack {
                            theme.surface
                            StarField()
                            RadialGradient(colors: [rgb(0x2F59FC), .clear], center: UnitPoint(x: 0.40, y: 1.335),
                                           startRadius: 0, endRadius: size.height * 0.46)
                        }
                    }.clipShape(nightShape).overlay(nightShape.strokeBorder(theme.line))
                VStack(spacing: 14) {
                    ForEach(0..<3, id: \.self) { i in
                        statsButton {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Image(systemName: ["desktopcomputer", "leaf", "timer"][i])
                                        .frame(width: 32, height: 32).background(rgb(0x10152D), in: Circle())
                                    Spacer()
                                    Image(systemName: "arrow.up.right").foregroundStyle(theme.ink)
                                        .frame(width: 29, height: 29).background(rgb(0x10152D).opacity(0.82), in: Circle())
                                }
                                Spacer(minLength: 0)
                                metricName(i)
                                metricValue(i)
                            }.padding(compact ? 15 : 22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                                .background {
                                    if i == 0 {
                                        LinearGradient(colors: [rgb(0xBBCDFF), rgb(0x375EEB), rgb(0x182344), theme.surface],
                                                       startPoint: .top, endPoint: UnitPoint(x: 0.49, y: 0.64))
                                    } else {
                                        ZStack {
                                            theme.surface
                                            RadialGradient(colors: [rgb(i == 1 ? 0x254997 : 0x38358C), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 160)
                                        }
                                    }
                                }.clipShape(nightShape).overlay(nightShape.strokeBorder(theme.line))
                        }
                    }
                }.frame(width: min(size.width * 0.275, 284))
            }
        }.padding(.horizontal, compact ? 20 : 28).padding(.top, model.banner == nil ? 44 : 12).padding(.bottom, 28)
    }

    private var nightShape: RoundedRectangle { RoundedRectangle(cornerRadius: 28, style: .continuous) }

    private func desk(_ size: CGSize) -> some View {
        let small = size.height < 610
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(L("概览")).foregroundStyle(theme.muted)
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(theme.muted)
                Text(model.now.formatted(.dateTime.month().day().weekday().locale(L10n.locale))).fontWeight(.medium)
                Spacer()
                TrackingModeMenu(model: model).fixedSize()
            }.padding(.bottom, 18)
            Divider()
            Spacer(minLength: 12)
            HStack {
                Text(status).font(.system(size: 23, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                HStack(spacing: 2) {
                    modeButton(.interval, title: L("周期休息"))
                    modeButton(.pomodoro, title: L("番茄专注"))
                }.padding(3).background(theme.sidebar, in: RoundedRectangle(cornerRadius: 10))
                    .disabled(model.resting)
            }
            HStack(spacing: 14) {
                clock(size: min(112, size.width * 0.13))
                Spacer(minLength: 0)
                controls
            }.padding(.vertical, small ? 4 : 10)
            progressLine
            duration.padding(.top, 9)
            Spacer(minLength: 14)
            Divider()
            Spacer(minLength: 14)
            HStack {
                Text(L("今日概览")).font(.system(size: 22, weight: .semibold))
                Spacer()
                Button { model.selectedPage = "使用统计" } label: {
                    HStack { Text(L("查看统计")); Image(systemName: "chevron.right").font(.system(size: 11)) }
                }.buttonStyle(.plain).foregroundStyle(theme.muted)
            }
            HStack(spacing: 14) {
                ForEach(0..<3, id: \.self) { i in
                    statsButton {
                        VStack(spacing: 6) {
                            DeskFolder(index: i).frame(height: min(small ? 84 : 136, size.width * 0.165))
                                .padding(.bottom, 14)
                            metricName(i)
                            metricValue(i)
                        }.padding(.vertical, 14).frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                }
            }.padding(.top, 10)
            Spacer(minLength: 6)
        }.padding(.horizontal, 32).padding(.top, model.banner == nil ? 42 : 14).padding(.bottom, 16)
    }

    private func statsButton<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Button { model.selectedPage = "使用统计" } label: { content().contentShape(Rectangle()) }
            .buttonStyle(.plain).help(L("查看统计"))
    }
    private func metricName(_ index: Int) -> some View {
        Text([L("今日使用"), L("今日休息"), L("今日番茄")][index])
            .font(.system(size: 14, weight: .medium)).foregroundStyle(theme.muted)
            .lineLimit(1).minimumScaleFactor(0.77)
    }
    private func metricValue(_ index: Int) -> some View {
        let today = model.today
        let values = [AppModel.duration(today.usageSeconds), L("%@ 次", today.breaksCompleted + today.naturalBreaks), L("%@ 个", today.pomodoros)]
        return Text(values[index]).font(.system(size: theme == .midnight ? 30 : 23, weight: .semibold, design: theme.clockDesign))
            .lineLimit(1).minimumScaleFactor(0.60)
    }

    private func clock(size: CGFloat) -> some View {
        Text(model.remainingText)
            .font(.system(size: size, weight: theme.clockWeight, design: theme.clockDesign))
            .monospacedDigit().tracking(-size * 0.045).lineLimit(1).minimumScaleFactor(0.55)
            .foregroundStyle(LinearGradient(colors: theme == .midnight ? [rgb(0x7EA6FF), .white] : [theme.ink, theme.ink],
                                             startPoint: .leading, endPoint: .trailing))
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
        return Button { model.change(\.mode, to: mode) } label: {
            Text(title).font(.system(size: 14, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? theme.ink : theme.muted)
                .frame(width: 110, height: 32)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: theme == .paper ? 8 : 18)
                            .fill(theme == .midnight ? rgb(0x2957CF) : theme == .dopamine ? butter : theme.surface)
                            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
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

    private var actionIcon: some View {
        Image(systemName: model.reminderRest ? "forward.end.fill" : (!model.started || model.engine.paused ? "play.fill" : "pause.fill"))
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
                else if model.started { model.pause() }
                else { model.begin() }
            } label: {
                HStack(spacing: 9) {
                    if theme != .dopamine { actionIcon }
                    Text(model.reminderRest ? L("跳过本次休息") : !model.started ? L("开始自动监测") : model.engine.paused ? L("继续计时") : L("暂停计时"))
                    if theme == .dopamine {
                        actionIcon.font(.system(size: 13, weight: .bold)).foregroundStyle(theme.ink)
                            .frame(width: 32, height: 32).background(butter, in: Circle())
                    }
                }.font(.system(size: 16, weight: .semibold))
                    .padding(.leading, theme == .dopamine ? 24 : 18).padding(.trailing, theme == .dopamine ? 6 : 18)
                    .frame(minWidth: theme == .dopamine ? 0 : 148, minHeight: 50)
            }.buttonStyle(ClockButtonStyle(theme: theme, primary: true)).disabled(model.blockingRest)
            Button { model.restart() } label: {
                Image(systemName: "arrow.counterclockwise").frame(width: 48, height: 48)
            }.buttonStyle(ClockButtonStyle(theme: theme))
                .accessibilityLabel(L("重新开始本轮")).help(L("重新开始本轮")).disabled(!model.started || model.resting)
        }
    }

}
private struct ClockButtonStyle: ButtonStyle {
    let theme: AppTheme
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 18, weight: .medium))
            .foregroundStyle(primary ? Color.white : theme.ink)
            .background {
                if theme == .midnight && primary {
                    Capsule().fill(LinearGradient(colors: [rgb(0x5593FF), rgb(0x2840EB), rgb(0x4365FB)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: rgb(0x2757FF).opacity(0.74), radius: 14)
                } else {
                    Capsule().fill(primary ? theme.ink : theme.surface)
                }
            }
            .overlay(Capsule().strokeBorder(theme.ink.opacity(hovered ? 0.35 : theme == .midnight ? 0.22 : 0.10)))
            .shadow(color: .black.opacity(primary ? 0.11 : 0.05), radius: 6, y: 3)
            .contentShape(Capsule()).scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(enabled ? 1 : 0.44).onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
