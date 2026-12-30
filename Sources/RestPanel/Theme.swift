import SwiftUI
import RestCore

func rgb(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

extension AppTheme {
    var title: String { self == .dopamine ? L("多巴胺") : L("双环") }
    var scheme: ColorScheme { .light }
    var ink: Color { self == .dopamine ? rgb(0x1A191A) : rgb(0x080808) }
    var muted: Color { self == .dopamine ? rgb(0x646368) : rgb(0x636363) }
    var accent: Color { self == .dopamine ? ink : rgb(0xC94003) }
    var base: Color { self == .dopamine ? rgb(0xFAF7F0) : rgb(0xF1F1EF) }
    var sidebar: Color { self == .dopamine ? rgb(0xFFFCF7) : base }
    var surface: Color { self == .dopamine ? .white : rgb(0xFAFAFA) }
    var secondaryAccent: Color { self == .dopamine ? rgb(0x287665) : accent }
    var clockDesign: Font.Design { .rounded }
    var clockWeight: Font.Weight { .bold }
    var panelRadius: CGFloat { self == .dopamine ? 24 : 20 }
    var line: Color { ink.opacity(0.09) }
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
                if immersive && theme == .dopamine {
                    Pebble(kind: .bean, color: butter, asleep: true)
                        .frame(width: r * 0.35, height: r * 0.29)
                        .position(x: g.size.width * 0.08, y: g.size.height * 0.82)
                    Pebble(kind: .flower, color: blush, asleep: true)
                        .frame(width: r * 0.27, height: r * 0.25)
                        .position(x: g.size.width * 0.91, y: g.size.height * 0.14)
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
                            case .twinDial:
                                TwinDial(seconds: 24 * 60 + 36).padding(.vertical, 8)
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
