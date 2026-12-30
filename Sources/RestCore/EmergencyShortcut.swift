import Foundation

public struct EmergencyShortcut: Codable, Equatable, Sendable {
    public static let control = 1, option = 2, shift = 4, command = 8
    public let keyCode: UInt16
    public let modifiers: Int
    public let keyName: String
    public init(keyCode: UInt16, modifiers: Int, keyName: String) {
        self.keyCode = keyCode; self.modifiers = modifiers; self.keyName = keyName
    }
    public static let defaultShortcut = EmergencyShortcut(keyCode: 53, modifiers: control, keyName: "Esc")
    public var display: String {
        var text = ""
        for (mask, label) in [(Self.control, "⌃"), (Self.option, "⌥"), (Self.shift, "⇧"), (Self.command, "⌘")] {
            if modifiers & mask != 0 { text += label }
        }
        return text + keyName
    }
    public var validationMessage: String? {
        guard modifiers > 0, modifiers & ~15 == 0 else { return "请同时按住至少一个修饰键（Control、Option、Shift 或 Command）。" }
        guard keyCode <= 126, !(54...63).contains(keyCode), !keyName.isEmpty, keyName.count <= 24 else { return "请选择字母、数字、Esc 或功能键。" }
        if modifiers == Self.shift { return "Shift 单独与字符组合容易影响输入，请加上 Control、Option 或 Command。" }
        let cmd = modifiers & Self.command != 0
        if cmd && [12, 13, 4, 48, 49].contains(keyCode) {
            return "该组合与退出、关闭窗口、隐藏、应用切换或系统搜索等常用操作冲突，请换一组。"
        }
        if cmd && modifiers & Self.option != 0 && keyCode == 53 { return "该组合用于 macOS 强制退出窗口，请换一组。" }
        if cmd && modifiers & Self.control != 0 && keyCode == 12 { return "该组合用于锁定屏幕，请换一组。" }
        if cmd && modifiers & Self.shift != 0 && [20, 21, 23].contains(keyCode) { return "该组合与 macOS 截屏操作冲突，请换一组。" }
        if modifiers == Self.control && [48, 123, 124, 125, 126].contains(keyCode) { return "该组合常用于窗口或桌面切换，请换一组。" }
        return nil
    }
    public func matches(keyCode: UInt16, modifiers: Int) -> Bool {
        self.keyCode == keyCode && self.modifiers == modifiers
    }
}
