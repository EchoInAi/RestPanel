import AppKit
import SwiftUI

/// Selected Q concept rebuilt as geometry, shared by all exported sizes and the UI.
enum ClosedEyesGeometry {
    static let blue = NSColor(srgbRed: 21 / 255, green: 85 / 255, blue: 245 / 255, alpha: 1)
    static let background = NSColor(srgbRed: 250 / 255, green: 250 / 255, blue: 247 / 255, alpha: 1)
    static let curves: [[CGPoint]] = [
        [CGPoint(x: 204, y: 494), CGPoint(x: 274, y: 562), CGPoint(x: 388, y: 562), CGPoint(x: 458, y: 494)],
        [CGPoint(x: 566, y: 494), CGPoint(x: 636, y: 562), CGPoint(x: 750, y: 562), CGPoint(x: 820, y: 494)]
    ]
    static var path: CGPath {
        let centerline = CGMutablePath()
        for points in curves {
            centerline.move(to: points[0])
            centerline.addCurve(to: points[3], control1: points[1], control2: points[2])
        }
        return centerline.copy(strokingWithWidth: 44, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }
    static var svgPaths: String {
        curves.map { p in
            "<path d=\"M\(Int(p[0].x)) \(Int(p[0].y)) C\(Int(p[1].x)) \(Int(p[1].y)) \(Int(p[2].x)) \(Int(p[2].y)) \(Int(p[3].x)) \(Int(p[3].y))\"/>"
        }.joined(separator: "\n")
    }
    static var symbolSVG: String {
        "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\"><title>到点 · 闭目</title><g fill=\"none\" stroke=\"#1555F5\" stroke-width=\"44\" stroke-linecap=\"round\">\(svgPaths)</g></svg>"
    }
    static var iconSVG: String {
        symbolSVG.replacingOccurrences(of: "<g fill=", with: "<rect x=\"72\" y=\"72\" width=\"880\" height=\"880\" rx=\"196\" fill=\"#FAFAF7\"/><g fill=")
    }
    static func menuImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let bounds = path.boundingBoxOfPath
            let scale = (rect.width - 2) / bounds.width
            context.translateBy(x: rect.midX, y: rect.midY)
            context.scaleBy(x: scale, y: -scale)
            context.translateBy(x: -bounds.midX, y: -bounds.midY)
            context.addPath(path); context.setFillColor(NSColor.black.cgColor); context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "到点 · 闭目"
        return image
    }
}

struct ClosedEyesMark: Shape {
    func path(in rect: CGRect) -> Path {
        let source = ClosedEyesGeometry.path
        let bounds = source.boundingBoxOfPath
        let scale = min(rect.width / bounds.width, rect.height / bounds.height)
        var transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -bounds.midX, y: -bounds.midY)
        return Path(source.copy(using: &transform)!)
    }
}
