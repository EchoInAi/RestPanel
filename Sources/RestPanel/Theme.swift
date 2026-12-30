import SwiftUI
import RestCore

private func rgb(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

extension AppTheme {
    var title: String {
        switch self { case .surreal: return L("超现实主义"); case .blackTech: return L("黑色极简科技"); case .dopamine: return L("多巴胺") }
    }
    var scheme: ColorScheme { self == .dopamine ? .light : .dark }
    var ink: Color { self == .dopamine ? rgb(0x191B25) : rgb(0xF9F8FF) }
    var muted: Color { self == .dopamine ? rgb(0x606474) : rgb(0xB9BCCB) }
    var accent: Color {
        switch self { case .surreal: return rgb(0xF8D697); case .blackTech: return rgb(0xCBF36C); case .dopamine: return rgb(0x1858DE) }
    }
    var base: Color {
        switch self { case .surreal: return rgb(0x201931); case .blackTech: return rgb(0x090B0D); case .dopamine: return rgb(0xFAFBFF) }
    }
    var sidebar: Color {
        switch self { case .surreal: return rgb(0x211C33); case .blackTech: return rgb(0x111415); case .dopamine: return rgb(0xF2F4F9) }
    }
    var surface: Color {
        switch self { case .surreal: return rgb(0x362B49); case .blackTech: return rgb(0x191C1D); case .dopamine: return .white }
    }
    var selection: Color { accent.opacity(self == .dopamine ? 0.11 : 0.15) }
    var secondaryAccent: Color {
        switch self { case .surreal: return rgb(0xE2B0FE); case .blackTech: return rgb(0x83DECF); case .dopamine: return rgb(0x008973) }
    }
    var spectrum: [Color] {
        switch self {
        case .dopamine: return [0xFF537C, 0xFF8A45, 0xFFD64B, 0x58DA96, 0x0CCCD6, 0x3980FF, 0x8864FF, 0xE754D4, 0xFF537C].map(rgb)
        case .surreal: return [0xFFE1A1, 0xF89199, 0xD07CEB, 0x9B8DF5, 0xE3A1F1, 0xFFE1A1].map(rgb)
        case .blackTech: return [0xD5FF60, 0x82E898, 0x47DCCD, 0xCDF469, 0xD5FF60].map(rgb)
        }
    }
    var clockDesign: Font.Design { self == .blackTech ? .monospaced : .rounded }
    var clockWeight: Font.Weight { .medium }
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
            let radius = max(g.size.width, g.size.height) * 0.8
            let color = theme.spectrum
            ZStack {
                theme.base
                if theme != .blackTech {
                    RadialGradient(colors: [color[1].opacity(immersive ? 0.44 : 0.07), .clear],
                                   center: .topTrailing, startRadius: 0, endRadius: radius)
                    RadialGradient(colors: [color[3].opacity(immersive ? 0.48 : 0.08), .clear],
                                   center: .bottomLeading, startRadius: 0, endRadius: radius)
                    RadialGradient(colors: [color[color.count - 2].opacity(immersive ? 0.34 : 0.06), .clear],
                                   center: .bottomTrailing, startRadius: 0, endRadius: radius)
                    if immersive {
                        RadialGradient(colors: [theme.base.opacity(0.95), .clear],
                                       center: .center, startRadius: 0, endRadius: radius * 0.65)
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ThemePicker: View {
    @ObservedObject var model: AppModel
    var body: some View {
        HStack(spacing: 16) {
            ForEach(AppTheme.allCases, id: \.self) { choice in
                let selected = model.settings.theme == choice
                Button { model.change(\.theme, to: choice) } label: {
                    VStack(spacing: 10) {
                        ThemeBackdrop(theme: choice, immersive: true)
                            .overlay {
                                Circle().stroke(AngularGradient(colors: choice.spectrum, center: .center), lineWidth: 3)
                                    .frame(width: 62, height: 62)
                                Text("30:00").font(.system(size: 14, weight: .medium, design: choice.clockDesign)).foregroundStyle(choice.ink)
                            }
                            .frame(height: 96).clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(selected ? model.settings.theme.accent : model.settings.theme.ink.opacity(0.12), lineWidth: selected ? 2 : 1))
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
