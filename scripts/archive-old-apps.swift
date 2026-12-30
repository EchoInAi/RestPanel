import AppKit
import CryptoKit
import Foundation

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath).standardizedFileURL
guard root.lastPathComponent == "RestPanel", fm.fileExists(atPath: root.appendingPathComponent("Package.swift").path) else {
    fatalError("Run from the RestPanel project")
}
let formatter = DateFormatter()
formatter.locale = Locale(identifier: "en_US_POSIX")
formatter.dateFormat = "yyyy-MM-dd"
let date = ProcessInfo.processInfo.environment["APP_DATE"] ?? formatter.string(from: Date())
let archiveDirectory = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/RestPanel/Archives")
var apps: [URL] = []
for folder in ["dist", ".build"] {
    if let iterator = fm.enumerator(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil, options: [.skipsPackageDescendants]) {
        for case let url as URL in iterator where url.pathExtension == "app" {
            if Bundle(url: url)?.bundleIdentifier == "app.restpanel.desktop" { apps.append(url) }
        }
    }
}
let running = NSRunningApplication.runningApplications(withBundleIdentifier: "app.restpanel.desktop").compactMap(\.bundleURL)
guard !apps.contains(where: { running.contains($0) }) else { fatalError("An old project copy is running; archive aborted") }
func run(_ path: String, _ args: [String]) throws {
    let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    try p.run(); p.waitUntilExit()
    if p.terminationStatus != 0 { throw NSError(domain: "ArchiveCommand", code: Int(p.terminationStatus)) }
}
try fm.createDirectory(at: archiveDirectory, withIntermediateDirectories: true)
for app in apps.sorted(by: { $0.path < $1.path }) {
    let version = Bundle(url: app)?.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    guard version.range(of: "^[0-9]+(\\.[0-9]+)*$", options: .regularExpression) != nil else { fatalError("Invalid version") }
    let digest = SHA256.hash(data: Data(app.path.utf8)).prefix(4).map { String(format: "%02x", $0) }.joined()
    let archive = archiveDirectory.appendingPathComponent("RestPanel旧副本-\(digest)-codex-\(date)-v\(version).zip")
    guard !fm.fileExists(atPath: archive.path) else { fatalError("Archive already exists; preserve it and inspect before retrying") }
    try run("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc", "--keepParent", app.path, archive.path])
    try run("/usr/bin/unzip", ["-t", archive.path])
    // Exact enumerated app only. A verified recoverable ZIP exists before removal.
    try fm.removeItem(at: app)
    print("ARCHIVED \(app.path) -> \(archive.path)")
}
print("Archived \(apps.count) old app copies; /Applications/RestPanel.app and user state were not touched.")
