import SwiftUI
import RestCore

func rgb(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

extension AppTheme {
    var title: String {
        switch self {
        case .dopamine: return L("多巴胺")
        case .midnight: return L("深海蓝")
        case .paper: return L("纸白")
        }
    }
    var scheme: ColorScheme { self == .midnight ? .dark : .light }
    var ink: Color { self == .midnight ? rgb(0xF5F7FF) : rgb(0x1A191A) }
    var muted: Color { self == .midnight ? rgb(0xBCC6E3) : rgb(0x646368) }
    var accent: Color {
        switch self { case .dopamine: return ink; case .midnight: return rgb(0x91B4FF); case .paper: return rgb(0x315EBE) }
    }
    var base: Color {
        switch self { case .dopamine: return rgb(0xFAF7F0); case .midnight: return rgb(0x18223D); case .paper: return .white }
    }
    var sidebar: Color {
        switch self { case .dopamine: return rgb(0xFFFCF7); case .midnight: return rgb(0x131B32); case .paper: return rgb(0xF7F7F8) }
    }
    var surface: Color { self == .midnight ? rgb(0x171F39) : .white }
    var secondaryAccent: Color {
        switch self { case .dopamine: return rgb(0x287665); case .midnight: return rgb(0x8ACBFF); case .paper: return rgb(0x6675DA) }
    }
    var clockDesign: Font.Design { self == .dopamine ? .rounded : .default }
    var clockWeight: Font.Weight { self == .dopamine ? .bold : .medium }
    var panelRadius: CGFloat { self == .paper ? 12 : 24 }
    var line: Color { ink.opacity(self == .midnight ? 0.16 : 0.09) }
}

private struct AppThemeKey: EnvironmentKey { static let defaultValue = AppTheme.defaultTheme }
extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

struct ThemeBackdrop: View {
    let theme: AppTheme
    var immersive = false
    var body: some View {
        GeometryReader { g in
            let r = max(g.size.width, g.size.height)
            ZStack {
                theme.base
                if theme == .midnight {
                    RadialGradient(colors: [rgb(0x3454A0).opacity(0.75), .clear], center: .trailing, startRadius: 0, endRadius: r * 0.77)
                    RadialGradient(colors: [rgb(0xB07B61).opacity(0.32), .clear], center: .bottomLeading, startRadius: 0, endRadius: r * 0.4)
                    if immersive {
                        RadialGradient(colors: [rgb(0x487BFF), .clear], center: UnitPoint(x: 0.52, y: 1.2), startRadius: 0, endRadius: r * 0.52)
                        StarField()
                    }
                } else if immersive && theme == .dopamine {
                    Pebble(kind: .bean, color: butter, asleep: true)
                        .frame(width: r * 0.35, height: r * 0.29)
                        .position(x: g.size.width * 0.08, y: g.size.height * 0.82)
                    Pebble(kind: .flower, color: blush, asleep: true)
                        .frame(width: r * 0.27, height: r * 0.25)
                        .position(x: g.size.width * 0.91, y: g.size.height * 0.14)
                } else if immersive {
                    LinearGradient(colors: [.white, rgb(0xEBF2FF)], startPoint: .center, endPoint: .bottom)
                }
            }.clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ThemePicker: View {
    @ObservedObject var model: AppModel
    var body: some View {
        HStack(spacing: 14) {
            ForEach(AppTheme.allCases, id: \.self) { choice in
                let selected = model.settings.theme == choice
                Button { model.change(\.theme, to: choice) } label: {
                    VStack(spacing: 10) {
                        ZStack {
                            choice.base
                            switch choice {
                            case .dopamine: PebbleFriends(asleep: false).padding(5)
                            case .midnight:
                                ThemeBackdrop(theme: .midnight, immersive: true)
                                Orbit(fraction: 0.84).padding(14)
                                Text("30:00").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                            case .paper: DeskFolder(index: 1).padding(12)
                            }
                        }.frame(maxWidth: .infinity).frame(height: 106).clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? model.settings.theme.accent : model.settings.theme.line, lineWidth: selected ? 2 : 1))
                        HStack(spacing: 6) {
                            if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(model.settings.theme.accent) }
                            Text(choice.title).font(.system(size: 13, weight: selected ? .semibold : .regular))
                        }.lineLimit(1).minimumScaleFactor(0.85)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(choice.title + (selected ? L("，已选择") : L("，切换主题")))
            }
        }
    }
}
