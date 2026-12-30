import AppKit
import Foundation

// Invoked only by install-app.sh after signature, bundle and architecture checks.
let args = Array(CommandLine.arguments.dropFirst())
let checkOnly = args.first == "--check"
let paths = checkOnly ? Array(args.dropFirst()) : args
guard paths.count == 1 else { fatalError("Expected validated source app") }
let fm = FileManager.default
let source = URL(fileURLWithPath: paths[0]).standardizedFileURL
let destination = URL(fileURLWithPath: "/Applications/到点.app")
let legacy = URL(fileURLWithPath: "/Applications/RestPanel.app")
let managed = [destination, legacy]
let expectedID = "app.restpanel.desktop"
func fail(_ message: String) -> Never { fputs(message + "\n", stderr); exit(1) }
guard source.lastPathComponent == "到点.app", Bundle(url: source)?.bundleIdentifier == expectedID else { fail("Unexpected app identity") }
for location in managed where fm.fileExists(atPath: location.path) {
    guard Bundle(url: location)?.bundleIdentifier == expectedID else {
        fail("The installation or migration path belongs to another app; nothing was replaced.")
    }
}
if checkOnly { print("Validated fixed destination: \(destination.path)"); exit(0) }
let running = NSRunningApplication.runningApplications(withBundleIdentifier: expectedID)
guard running.allSatisfy({ app in app.bundleURL.map { managed.contains($0.standardizedFileURL) } ?? false }) else {
    fail("A copy is running outside the managed installation paths; quit that copy before installing.")
}
// The delegate may reject a normal quit during strict rest. Never force-kill it.
for app in running { _ = app.terminate() }
let timeout = Date().addingTimeInterval(12)
while running.contains(where: { !$0.isTerminated }) && Date() < timeout {
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}
guard running.allSatisfy(\.isTerminated) else {
    fail("The app did not exit, possibly because a strict rest is active. Finish the rest and retry; installation was not changed.")
}
let stagingDirectory = destination.deletingLastPathComponent().appendingPathComponent(".RestPanel-update-" + UUID().uuidString)
defer { try? fm.removeItem(at: stagingDirectory) }
do {
    try fm.createDirectory(at: stagingDirectory, withIntermediateDirectories: false)
    let staged = stagingDirectory.appendingPathComponent("到点.app")
    try fm.copyItem(at: source, to: staged)
    if fm.fileExists(atPath: destination.path) {
        _ = try fm.replaceItemAt(destination, withItemAt: staged, backupItemName: nil, options: .usingNewMetadataOnly)
    } else {
        try fm.moveItem(at: staged, to: destination)
    }
    // install-app.sh has archived the legacy app before this one-time removal.
    if fm.fileExists(atPath: legacy.path) { try fm.removeItem(at: legacy) }
    print("Installed: \(destination.path)")
} catch {
    try? fm.removeItem(at: stagingDirectory)
    fail("Install failed: \(error.localizedDescription). A ZIP backup of the previous installed app is kept in dist.")
}
if !running.isEmpty {
    let config = NSWorkspace.OpenConfiguration()
    config.activates = false
    var finished = false
    NSWorkspace.shared.openApplication(at: destination, configuration: config) { _, error in
        if let error { fputs("Installed; reopen manually: \(error.localizedDescription)\n", stderr) }
        finished = true
    }
    let launchTimeout = Date().addingTimeInterval(10)
    while !finished && Date() < launchTimeout { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
}
