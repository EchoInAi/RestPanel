import SwiftUI

let butter = rgb(0xFFE276)
let blush = rgb(0xFFAFBD)
let mint = rgb(0xB8E3D4)
let sky = rgb(0xAAD8FF)

/// The characters share the menu bar mark when their eyes close.
struct Pebble: View {
    enum Kind { case bean, cloud, flower, drop }
    let kind: Kind
    let color: Color
    var asleep = false
    var body: some View {
        Canvas { ctx, bounds in
            ctx.scaleBy(x: bounds.width / 100, y: bounds.height / 100)
            var p = Path()
            switch kind {
            case .bean:
                p.move(to: .init(x: 8, y: 37))
                p.addCurve(to: .init(x: 73, y: 4), control1: .init(x: 22, y: 19), control2: .init(x: 53, y: -6))
                p.addCurve(to: .init(x: 86, y: 91), control1: .init(x: 101, y: 17), control2: .init(x: 106, y: 74))
                p.addCurve(to: .init(x: 8, y: 37), control1: .init(x: 66, y: 111), control2: .init(x: -18, y: 73))
            case .cloud:
                p.move(to: .init(x: 3, y: 62))
                p.addCurve(to: .init(x: 60, y: 2), control1: .init(x: 6, y: 34), control2: .init(x: 25, y: 0))
                p.addCurve(to: .init(x: 98, y: 55), control1: .init(x: 90, y: 2), control2: .init(x: 96, y: 33))
                p.addCurve(to: .init(x: 39, y: 97), control1: .init(x: 103, y: 89), control2: .init(x: 68, y: 99))
                p.addCurve(to: .init(x: 3, y: 62), control1: .init(x: 11, y: 95), control2: .init(x: -1, y: 88))
            case .flower:
                for i in 0..<6 {
                    let a = Double(i) * .pi / 3
                    p.addEllipse(in: CGRect(x: 25 + 24 * cos(a), y: 24 + 24 * sin(a), width: 50, height: 52))
                }
                p.addEllipse(in: CGRect(x: 20, y: 20, width: 60, height: 60))
            case .drop:
                p.addRoundedRect(in: CGRect(x: 2, y: 4, width: 96, height: 92), cornerSize: CGSize(width: 39, height: 39))
            }
            ctx.fill(p, with: .color(color))
            let x: CGFloat = kind == .cloud ? 62 : kind == .bean ? 51 : 48
            let y: CGFloat = kind == .cloud ? 55 : kind == .bean ? 63 : 55
            if asleep {
                ctx.fill(ClosedEyesMark().path(in: CGRect(x: x - 15, y: y - 4, width: 30, height: 9)), with: .color(rgb(0x19181A)))
            } else {
                for dx: CGFloat in [-6.5, 6.5] {
                    ctx.fill(Path(ellipseIn: CGRect(x: x + dx - 3.7, y: y - 6, width: 7.4, height: 12)), with: .color(rgb(0x19181A)))
                }
            }
        }.accessibilityHidden(true)
    }
}

struct PebbleFriends: View {
    var asleep: Bool
    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                Pebble(kind: .bean, color: butter, asleep: asleep)
                    .frame(width: d * 0.74, height: d * 0.64).rotationEffect(.degrees(-8))
                    .offset(x: d * 0.105, y: d * 0.14)
                Pebble(kind: .cloud, color: rgb(0xF0EEE9), asleep: asleep)
                    .frame(width: d * 0.64, height: d * 0.61).rotationEffect(.degrees(9))
                    .offset(x: -d * 0.085, y: -d * 0.18)
                Pebble(kind: .flower, color: blush, asleep: asleep)
                    .frame(width: d * 0.30, height: d * 0.30).rotationEffect(.degrees(-14))
                    .offset(x: -d * 0.31, y: d * 0.245)
                Image(systemName: "sparkle").foregroundStyle(rgb(0x212021)).font(.system(size: d * 0.092))
                    .offset(x: d * 0.30, y: -d * 0.315)
                Image(systemName: "sparkle").foregroundStyle(mint).font(.system(size: d * 0.066))
                    .offset(x: d * 0.396, y: -d * 0.24)
            }.frame(width: geo.size.width, height: geo.size.height)
        }.accessibilityHidden(true)
    }
}

struct StarField: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 1...64 {
                let x = CGFloat((i * 97 + i * i * 3) % 211) / 211 * size.width
                let y = CGFloat((i * 137 + i * i) % 223) / 223 * size.height
                let d: CGFloat = i.isMultiple(of: 5) ? 2.4 : 1.2
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(.white.opacity(0.32)))
            }
        }.accessibilityHidden(true)
    }
}

struct Orbit: View {
    let fraction: Double
    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            let glow = AngularGradient(colors: [rgb(0xEEFAFF), rgb(0x71BBFF), rgb(0x285AFF), rgb(0x3941FC), rgb(0x8AB8FF), .white], center: .center)
            ZStack {
                Circle().fill(RadialGradient(colors: [rgb(0x0E142B), rgb(0x192B60), rgb(0x2F52AB)],
                                              center: .center, startRadius: d * 0.22, endRadius: d * 0.53))
                Circle().stroke(.white.opacity(0.16), lineWidth: d * 0.024)
                Circle().trim(from: 0, to: fraction).stroke(glow, style: StrokeStyle(lineWidth: d * 0.024, lineCap: .round))
                    .rotationEffect(.degrees(-90)).shadow(color: rgb(0x3976FF), radius: d * 0.035)
                Circle().stroke(.white.opacity(0.27), lineWidth: 0.8).padding(d * 0.045)
                Circle().fill(.white).frame(width: d * 0.041, height: d * 0.041)
                    .shadow(color: .white, radius: 5).offset(y: -d * 0.475).rotationEffect(.degrees(360 * fraction))
            }.frame(width: d * 0.95, height: d * 0.95).frame(width: geo.size.width, height: geo.size.height)
        }.accessibilityHidden(true)
    }
}

private struct FolderFront: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, r = w * 0.075
        var path = Path()
        path.move(to: CGPoint(x: r, y: 0))
        path.addLine(to: CGPoint(x: w - r, y: 0))
        path.addQuadCurve(to: CGPoint(x: w, y: r), control: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w * 0.97, y: h - r))
        path.addQuadCurve(to: CGPoint(x: w * 0.97 - r, y: h), control: CGPoint(x: w * 0.97, y: h))
        path.addLine(to: CGPoint(x: w * 0.03 + r, y: h))
        path.addQuadCurve(to: CGPoint(x: w * 0.03, y: h - r), control: CGPoint(x: w * 0.03, y: h))
        path.addLine(to: CGPoint(x: 0, y: r))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: .zero)
        path.closeSubpath()
        return path
    }
}

/// Artwork is drawn at a fixed aspect ratio, including when used as a theme swatch.
struct DeskFolder: View {
    let index: Int
    private var colors: [Color] {
        switch index {
        case 0: return [rgb(0xDAD6F3), rgb(0x978FBE), rgb(0x51496F)]
        case 1: return [rgb(0xB6DCFF), rgb(0x7AB0FF), rgb(0x3373EF)]
        default: return [rgb(0xFFEB99), rgb(0xFFCF4E), rgb(0xEDAA17)]
        }
    }
    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height * 1.28)
            let shape = RoundedRectangle(cornerRadius: d * 0.08, style: .continuous)
            ZStack {
                ZStack(alignment: .topLeading) {
                    shape.fill(colors[2]).frame(width: d * 0.92, height: d * 0.54).offset(y: d * 0.072)
                    shape.fill(colors[2]).frame(width: d * 0.48, height: d * 0.3)
                }.offset(y: d * 0.025)
                ForEach(0..<2, id: \.self) { n in
                    RoundedRectangle(cornerRadius: d * 0.04).fill(LinearGradient(colors: [.white, rgb(0xE6EBF6)], startPoint: .top, endPoint: .bottom))
                        .frame(width: d * 0.45, height: d * 0.51)
                        .overlay(alignment: .topLeading) {
                            VStack(alignment: .leading, spacing: d * 0.032) {
                                if index == 0 || n == 1 {
                                    ForEach(0..<3, id: \.self) { i in
                                        Capsule().fill(colors[1].opacity(0.38)).frame(width: d * (i == 0 ? 0.17 : 0.31), height: d * 0.023)
                                    }
                                } else {
                                    Image(systemName: index == 1 ? "leaf.fill" : "timer")
                                        .font(.system(size: d * 0.16)).foregroundStyle(colors[2])
                                }
                            }.padding(d * 0.055)
                        }.shadow(color: .black.opacity(0.14), radius: d * 0.025, y: d * 0.015)
                        .rotationEffect(.degrees(n == 0 ? -13 : 11))
                        .offset(x: d * (n == 0 ? -0.16 : 0.14), y: -d * (n == 0 ? 0.112 : 0.084))
                }
                FolderFront().fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                    .overlay(FolderFront().stroke(LinearGradient(colors: [.white.opacity(0.75), .clear, .black.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 1.4))
                    .frame(width: d, height: d * 0.455)
                    .overlay {
                        Image(systemName: ["desktopcomputer", "leaf.fill", "timer"][index])
                            .font(.system(size: d * 0.186, weight: .semibold)).foregroundStyle(.white.opacity(0.79))
                            .shadow(color: colors[2].opacity(0.3), radius: 1, y: 1)
                    }
                    .offset(y: d * 0.153)
                    .shadow(color: colors[2].opacity(0.32), radius: d * 0.063, y: d * 0.05)
            }.frame(width: geo.size.width, height: geo.size.height)
        }.accessibilityHidden(true)
    }
}

struct BlueGlass: View {
    var body: some View {
        Circle().fill(LinearGradient(colors: [rgb(0xAECFFF), rgb(0x3034EA), rgb(0x5DB0FF)], startPoint: .topLeading, endPoint: .bottom))
            .overlay(Circle().strokeBorder(.white.opacity(0.32)))
            .shadow(color: rgb(0x3863FF).opacity(0.45), radius: 9, y: 3)
    }
}
