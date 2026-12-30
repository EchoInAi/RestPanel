import AppKit
import Foundation

@main
struct IconBuilder {
static func main() throws {
let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
for size in [16, 32, 64, 128, 256, 512, 1024] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let context = NSGraphicsContext.current!.cgContext
    context.clear(CGRect(x: 0, y: 0, width: size, height: size))
    context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let background = NSBezierPath(roundedRect: NSRect(x: 72, y: 72, width: 880, height: 880), xRadius: 196, yRadius: 196)
    ClosedEyesGeometry.background.setFill(); background.fill()
    context.translateBy(x: 0, y: 1024); context.scaleBy(x: 1, y: -1)
    context.addPath(ClosedEyesGeometry.path)
    context.setFillColor(ClosedEyesGeometry.blue.cgColor); context.fillPath()
    NSGraphicsContext.restoreGraphicsState()
    let data = rep.representation(using: .png, properties: [:])!
    if size <= 512 && size != 64 { try data.write(to: destination.appendingPathComponent("icon_\(size)x\(size).png")) }
    if size >= 32 && size != 128 {
        let half = size / 2
        try data.write(to: destination.appendingPathComponent("icon_\(half)x\(half)@2x.png"))
    }
}

// PNG-backed ICNS entries avoid iconutil's GUI-service dependency in headless builds.
func bigEndianLength(_ value: Int) -> Data {
    var number = UInt32(value).bigEndian
    return withUnsafeBytes(of: &number) { Data($0) }
}
var entries = Data()
for (type, name) in [("icp4", "icon_16x16.png"), ("icp5", "icon_32x32.png"),
                     ("icp6", "icon_32x32@2x.png"), ("ic07", "icon_128x128.png"),
                     ("ic08", "icon_256x256.png"), ("ic09", "icon_512x512.png"),
                     ("ic10", "icon_512x512@2x.png")] {
    let png = try Data(contentsOf: destination.appendingPathComponent(name))
    entries.append(Data(type.utf8)); entries.append(bigEndianLength(png.count + 8)); entries.append(png)
}
var icns = Data("icns".utf8)
icns.append(bigEndianLength(entries.count + 8)); icns.append(entries)
try icns.write(to: destination.deletingLastPathComponent().appendingPathComponent("AppIcon.icns"))
if CommandLine.arguments.count >= 3 {
    let resources = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    try ClosedEyesGeometry.iconSVG.write(to: resources.appendingPathComponent("AppIcon.svg"), atomically: true, encoding: .utf8)
    let assets = resources.appendingPathComponent("AppIcon.icon/Assets", isDirectory: true)
    try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
    try ClosedEyesGeometry.symbolSVG.write(to: assets.appendingPathComponent("ClosedEyes.svg"), atomically: true, encoding: .utf8)
}
}
}
