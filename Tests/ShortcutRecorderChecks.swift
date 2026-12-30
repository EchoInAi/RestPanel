// Standalone native checks; does not start the application or lock the screen.
import AppKit
import Carbon
import SwiftUI
import RestCore

@MainActor final class AppModel: ObservableObject {
    @Published var settings = RestCore.Settings()
    var resting = false
    func setEmergencyShortcut(_ shortcut: EmergencyShortcut) -> Bool {
        guard shortcut.validationMessage == nil else { return false }
        settings.emergencyShortcut = shortcut
        return true
    }
}

@main struct ShortcutRecorderChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        let button = CaptureButton()
        var saved: [EmergencyShortcut] = []
        button.onRecord = { candidate in
            guard candidate.validationMessage == nil else { return false }
            saved.append(candidate); return true
        }
        func event(_ key: UInt16, _ flags: NSEvent.ModifierFlags, _ characters: String, repeatKey: Bool = false) -> NSEvent {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: repeatKey, keyCode: key)!
        }
        button.startCapture()
        assert(button.performKeyEquivalent(with: event(12, .command, "q")))
        assert(button.capturing && saved.isEmpty) // A menu shortcut is consumed and rejected.
        button.keyDown(with: event(53, [], "\u{1b}"))
        assert(!button.capturing && saved.isEmpty)
        button.startCapture()
        button.keyDown(with: event(6, [.control, .option], "z", repeatKey: true))
        assert(saved.isEmpty && button.capturing)
        button.keyDown(with: event(6, [.control, .option], "z"))
        assert(saved.last?.display == "⌃⌥Z" && !button.capturing)
        button.startCapture()
        _ = button.resignFirstResponder()
        assert(!button.capturing)
        print("PASS native recording, reserved menu interception, Esc cancellation, repeat and focus loss")

        let candidate = EmergencyShortcut(keyCode: 6, modifiers: 15, keyName: "Z")
        let flags = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(6, flags, EventHotKeyID(signature: 0x54455354, id: 1), GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &ref)
        assert(status == noErr && ref != nil)
        assert(candidate.conflictMessage() != nil)
        assert(UnregisterEventHotKey(ref!) == noErr)
        assert(candidate.conflictMessage() == nil)
        // Probe must release its registration rather than leaving an invisible listener.
        let finalStatus = RegisterEventHotKey(6, flags, EventHotKeyID(signature: 0x54455354, id: 2), GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &ref)
        assert(finalStatus == noErr)
        assert(UnregisterEventHotKey(ref!) == noErr)
        print("PASS occupied global shortcut detection and probe cleanup")
    }
}
