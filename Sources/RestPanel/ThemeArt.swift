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

/// A pair of round instruments. Minutes track the whole session, seconds make one turn per minute.
struct TwinDial: View {
    let seconds: Double
    var total: Double = 1800

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.height, geo.size.width * 0.432)
            let time = max(0, Int(ceil(seconds)))
            let remaining = min(1, max(0, seconds / max(total, 1)))
            HStack(spacing: 0) {
                DialFace(number: time / 60, caption: L("分钟"), fraction: remaining, size: d)
                VStack(spacing: d * 0.037) {
                    ForEach(0..<2, id: \.self) { _ in
                        Circle().fill(Color.black).frame(width: d * 0.036, height: d * 0.036)
                    }
                }.frame(width: d * 0.19)
                DialFace(number: time % 60, caption: L("秒"),
                         fraction: Double(time % 60) / 60, size: d)
            }.position(x: geo.size.width / 2, y: geo.size.height / 2)
        }.accessibilityElement(children: .ignore).accessibilityLabel(AppModel.time(seconds))
    }
}

private struct DialFace: View {
    let number: Int
    let caption: String
    let fraction: Double
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let d = size
        ZStack {
            Circle().fill(LinearGradient(colors: [rgb(0xFFFFFF), rgb(0xF8F8F6)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(.white, lineWidth: max(1, d * 0.005)))
                .shadow(color: .black.opacity(0.095), radius: d * 0.036, x: d * 0.008, y: d * 0.026)
                .shadow(color: .black.opacity(0.04), radius: d * 0.006, y: d * 0.006)
            Canvas { ctx, size in
                let radius = size.width / 2
                ctx.translateBy(x: radius, y: radius)
                for tick in 0..<60 {
                    let major = tick.isMultiple(of: 5)
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: -radius * 0.906))
                    line.addLine(to: CGPoint(x: 0, y: -radius * (major ? 0.81 : 0.86)))
                    ctx.stroke(line, with: .color(.black.opacity(major ? 0.84 : 0.26)),
                               style: StrokeStyle(lineWidth: d * (major ? 0.008 : 0.004), lineCap: .round))
                    ctx.rotate(by: .degrees(6))
                }
            }
            Circle().stroke(rgb(0xEDEDEB), lineWidth: d * 0.012)
                .frame(width: d * 0.742, height: d * 0.742)
            Circle().trim(from: 0, to: fraction)
                .stroke(rgb(0xDA480D), style: StrokeStyle(lineWidth: d * 0.012, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: d * 0.742, height: d * 0.742)
            RoundedRectangle(cornerRadius: d * 0.017, style: .continuous)
                .fill(rgb(0xFFB600))
                .overlay(RoundedRectangle(cornerRadius: d * 0.017).stroke(.white, lineWidth: d * 0.006))
                .frame(width: d * 0.055, height: d * 0.055)
                .rotationEffect(.degrees(45)).offset(y: -d * 0.371)
                .rotationEffect(.degrees(360 * fraction))
            VStack(spacing: d * 0.003) {
                ZStack {
                    Text(String(format: "%02d", number))
                        .font(.system(size: number >= 100 ? d * 0.267 : d * 0.355, weight: .heavy, design: .rounded))
                        .tracking(-d * 0.014).monospacedDigit().fixedSize()
                        .foregroundStyle(.black).id(number)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: -d * 0.038)),
                                                removal: .opacity.combined(with: .offset(y: d * 0.038))))
                }.animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: number)
                Text(caption).font(.system(size: d * 0.056, weight: .semibold, design: .rounded))
                    .foregroundStyle(rgb(0x6A6A69))
            }.offset(y: -d * 0.012)
        }.frame(width: d, height: d)
    }
}
