import AppKit
import Carbon
import SwiftUI
import RestCore

extension EmergencyShortcut {
    static func modifierMask(_ flags: NSEvent.ModifierFlags) -> Int {
        var result = 0
        if flags.contains(.control) { result |= control }
        if flags.contains(.option) { result |= option }
        if flags.contains(.shift) { result |= shift }
        if flags.contains(.command) { result |= command }
        return result
    }
    static func recorded(from event: NSEvent) -> EmergencyShortcut {
        let names: [UInt16: String] = [53: "Esc", 49: "Space", 36: "Return", 48: "Tab", 51: "Delete", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        let name = names[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased().trimmingCharacters(in: .controlCharacters) ?? ""
        return EmergencyShortcut(keyCode: event.keyCode, modifiers: modifierMask(event.modifierFlags), keyName: name)
    }
    /// Probe exclusive ownership then immediately release it; no persistent global listener.
    @MainActor func conflictMessage() -> String? {
        if let message = validationMessage { return L(message) }
        var flags: UInt32 = 0
        if modifiers & Self.control != 0 { flags |= UInt32(controlKey) }
        if modifiers & Self.option != 0 { flags |= UInt32(optionKey) }
        if modifiers & Self.shift != 0 { flags |= UInt32(shiftKey) }
        if modifiers & Self.command != 0 { flags |= UInt32(cmdKey) }
        var ref: EventHotKeyRef?
        let result = RegisterEventHotKey(UInt32(keyCode), flags, EventHotKeyID(signature: 0x52535450, id: 1), GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &ref)
        if let ref { UnregisterEventHotKey(ref) }
        if result == OSStatus(eventHotKeyExistsErr) { return L("这组快捷键已被系统或正在运行的应用占用，请换一组。") }
        if result != noErr { return L("系统未能检查这组快捷键（%@），请换一组或恢复默认。", result) }
        return nil
    }
}

struct ShortcutRecorder: NSViewRepresentable {
    @ObservedObject var model: AppModel
    func makeNSView(context: Context) -> CaptureButton {
        let button = CaptureButton()
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.font = .systemFont(ofSize: 14)
        button.setAccessibilityLabel(L("紧急退出快捷键，点击后按下新的组合"))
        button.target = button; button.action = #selector(CaptureButton.startCapture)
        return button
    }
    func updateNSView(_ button: CaptureButton, context: Context) {
        button.shortcut = model.settings.emergencyShortcut
        button.onRecord = { model.setEmergencyShortcut($0) }
        button.isEnabled = !model.resting
        if !button.capturing { button.title = L("%@ · 点击录入", button.shortcut.display) }
    }
}

final class CaptureButton: NSButton {
    var shortcut = EmergencyShortcut.defaultShortcut
    var onRecord: ((EmergencyShortcut) -> Bool)?
    private(set) var capturing = false
    override var acceptsFirstResponder: Bool { true }
    @objc func startCapture() {
        guard isEnabled else { return }
        capturing = true; title = L("按下组合键 · Esc 取消")
        window?.makeFirstResponder(self)
    }
    private func capture(_ event: NSEvent) {
        guard !event.isARepeat else { return }
        let flags = EmergencyShortcut.modifierMask(event.modifierFlags)
        if event.keyCode == 53 && flags == 0 { stopCapture(); return }
        if onRecord?(EmergencyShortcut.recorded(from: event)) == true { stopCapture() }
    }
    private func stopCapture() {
        capturing = false; title = L("%@ · 点击录入", shortcut.display)
    }
    override func keyDown(with event: NSEvent) {
        if capturing { capture(event) } else { super.keyDown(with: event) }
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if capturing { capture(event); return true }
        return super.performKeyEquivalent(with: event)
    }
    override func resignFirstResponder() -> Bool { stopCapture(); return super.resignFirstResponder() }
}
