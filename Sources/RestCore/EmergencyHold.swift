import Foundation

/// Shared by the safe shortcut practice and the real break window.
public struct EmergencyHold {
    public enum Event { case down, up, modifiersChanged }
    public let shortcut: EmergencyShortcut
    private var began: Double?
    public init(shortcut: EmergencyShortcut) { self.shortcut = shortcut }
    public mutating func reset() { began = nil }
    @discardableResult public mutating func receive(keyCode: UInt16, modifiers: Int, event: Event, at uptime: Double) -> Bool {
        if modifiers != shortcut.modifiers { began = nil }
        guard keyCode == shortcut.keyCode else { return false }
        if event == .down && shortcut.matches(keyCode: keyCode, modifiers: modifiers) {
            if began == nil { began = uptime }
            return true
        }
        if event == .up { began = nil; return true }
        return false
    }
    public mutating func progress(at uptime: Double, active: Bool, modifiers: Int) -> Double {
        guard active, modifiers == shortcut.modifiers, let began else { self.began = nil; return 0 }
        return min(1, max(0, (uptime - began) / 5))
    }
}
