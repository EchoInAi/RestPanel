import SwiftUI
import RestCore

private func rgb(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

extension AppTheme {
    var title: String {
        switch self { case .surreal: return L("超现实主义"); case .blackTech: return L("黑色极简科技"); case .dopamine: return L("多巴胺") }
    }
    var caption: String {
        switch self { case .surreal: return L("暮紫、月光与漂浮空间"); case .blackTech: return L("纯黑、冷白与信号绿"); case .dopamine: return L("奶油黄、莓粉与青绿") }
    }
    var scheme: ColorScheme { self == .dopamine ? .light : .dark }
    var ink: Color { self == .dopamine ? rgb(0x2E173E) : rgb(0xF7F2FF) }
    var muted: Color { self == .dopamine ? rgb(0x68516D) : rgb(0xC3B8D2) }
    var accent: Color {
        switch self { case .surreal: return rgb(0xF8D697); case .blackTech: return rgb(0xCBF36C); case .dopamine: return rgb(0x9F245D) }
    }
    var base: Color {
        switch self { case .surreal: return rgb(0x211A36); case .blackTech: return rgb(0x0C1012); case .dopamine: return rgb(0xFFF8DE) }
    }
    var sidebar: Color {
        switch self { case .surreal: return rgb(0x19142C); case .blackTech: return rgb(0x080B0D); case .dopamine: return rgb(0xFBE586) }
    }
    var surface: Color {
        switch self { case .surreal: return rgb(0x302443); case .blackTech: return rgb(0x171D21); case .dopamine: return rgb(0xF5E6F1) }
    }
    var selection: Color {
        switch self { case .surreal: return rgb(0x4D355F); case .blackTech: return rgb(0x26312B); case .dopamine: return rgb(0xEFADCE) }
    }
    var secondaryAccent: Color {
        switch self { case .surreal: return rgb(0xBC9CDC); case .blackTech: return rgb(0x72868E); case .dopamine: return rgb(0x60CFBF) }
    }
    var radius: CGFloat { self == .blackTech ? 5 : 14 }
    var clockDesign: Font.Design { self == .surreal ? .serif : self == .blackTech ? .monospaced : .rounded }
    var clockWeight: Font.Weight { self == .dopamine ? .semibold : .light }
}

private struct AppThemeKey: EnvironmentKey { static let defaultValue: AppTheme = .surreal }
extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

/// Static vector artwork: no animation, network imagery, or interference with controls.
struct ThemeBackdrop: View {
    let theme: AppTheme
    var immersive = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                theme.base
                if theme == .surreal {
                    LinearGradient(colors: [rgb(0x211A36), rgb(0x50365F), rgb(0x92677E)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(immersive ? 1 : 0.5)
                    // A luminous portal on a distant plane, with a suspended moon.
                    RoundedRectangle(cornerRadius: w * 0.16)
                        .fill(LinearGradient(colors: [rgb(0xC2A1CE), rgb(0x76528D), rgb(0x302544)], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: w * 0.16).stroke(rgb(0xE6C5E8).opacity(0.4), lineWidth: 1))
                        .frame(width: w * 0.25, height: h * 0.65).rotationEffect(.degrees(-12))
                        .position(x: w * 0.88, y: h * 0.70)
                    Circle().fill(LinearGradient(colors: [rgb(0xFFE9B7), rgb(0xD9AD8A)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: w * 0.13, height: w * 0.13).position(x: w * 0.15, y: h * 0.21)
                    Ellipse().fill(rgb(0x17132D).opacity(0.7)).frame(width: w * 1.3, height: h * 0.3)
                        .position(x: w * 0.5, y: h * 1.04)
                } else if theme == .dopamine {
                    Circle().fill(rgb(0xEFADCE)).frame(width: w * 0.30).position(x: w * 0.95, y: h * 0.14)
                    RoundedRectangle(cornerRadius: 34).fill(rgb(0x60CFBF)).frame(width: w * 0.2, height: h * 0.48)
                        .rotationEffect(.degrees(24)).position(x: w * 0.06, y: h * 0.85)
                    Circle().stroke(rgb(0xA583D1), lineWidth: immersive ? 18 : 9).frame(width: w * 0.17)
                        .position(x: w * 0.94, y: h * 0.94)
                } else {
                    Rectangle().fill(theme.accent.opacity(0.65)).frame(width: 32, height: 2)
                        .position(x: w * 0.92, y: h * 0.92)
                }
                if !immersive { theme.base.opacity(theme == .surreal ? 0.68 : 0.82) }
            }.clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ThemePicker: View {
    @ObservedObject var model: AppModel
    var body: some View {
        HStack(spacing: 10) {
            ForEach(AppTheme.allCases, id: \.self) { choice in
                Button { model.change(\.theme, to: choice) } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        ThemeBackdrop(theme: choice, immersive: true)
                            .overlay(Text("Aa  30:00").font(.system(size: 19, weight: choice.clockWeight, design: choice.clockDesign)).foregroundStyle(choice.ink))
                            .frame(height: 72).clipShape(RoundedRectangle(cornerRadius: choice.radius))
                        HStack(spacing: 3) {
                            Text(choice.title).font(.system(size: 11, weight: .semibold))
                            Spacer(minLength: 0)
                            if model.settings.theme == choice { Image(systemName: "checkmark.circle.fill") }
                        }
                    }.padding(10).background(model.settings.theme == choice ? model.settings.theme.selection : model.settings.theme.base, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(model.settings.theme == choice ? model.settings.theme.accent : .clear, lineWidth: 2))
                }.buttonStyle(.plain).accessibilityLabel(choice.title + (model.settings.theme == choice ? L("，已选择") : L("，切换主题")))
            }
        }
    }
}
