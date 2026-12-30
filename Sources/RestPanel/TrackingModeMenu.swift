import AppKit
import SwiftUI
import RestCore

/// Keep native menu tracking independent of the once-per-second clock updates.
struct TrackingModeMenu: NSViewRepresentable {
    @ObservedObject var model: AppModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.isBordered = false
        button.font = .systemFont(ofSize: 11)
        button.imagePosition = .imageLeading
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        let snapshot = Snapshot(tracking: model.settings.tracking,
                                style: model.settings.reminderStyle,
                                theme: model.settings.theme, resting: model.resting)
        guard snapshot != context.coordinator.snapshot else { return }
        context.coordinator.snapshot = snapshot
        button.isEnabled = !snapshot.resting
        button.toolTip = L("学习 / 视频会在无键鼠操作时继续计时；锁屏、睡眠和手动暂停仍停止累计。切换方式保留本轮进度，休息提醒可单独设置。")
        button.setAccessibilityLabel(L("计时方式"))
        let title = snapshot.tracking == .automatic ? L("自动监测") : L("学习 / 视频")
        button.setAccessibilityValue(title)
        let menu = NSMenu()
        menu.autoenablesItems = false
        let heading = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        heading.image = NSImage(systemSymbolName: snapshot.tracking == .automatic ? "desktopcomputer" : "play.rectangle", accessibilityDescription: nil)
        heading.attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: NSColor(snapshot.theme.muted), .font: NSFont.systemFont(ofSize: 11)])
        menu.addItem(heading)
        menu.addItem(section(L("计时方式")))
        for (mode, label) in [(TrackingMode.automatic, L("自动监测")), (.continuous, L("学习 / 视频"))] {
            let item = NSMenuItem(title: label, action: #selector(Coordinator.selectTracking(_:)), keyEquivalent: "")
            item.target = context.coordinator
            item.representedObject = mode.rawValue
            item.state = snapshot.tracking == mode ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let restItem = NSMenuItem(title: L("休息方式"), action: nil, keyEquivalent: "")
        let restMenu = NSMenu()
        restMenu.autoenablesItems = false
        for (style, label) in [(ReminderStyle.strict, L("强制休息")), (.flexible, L("可跳过休息")), (.soundOnly, L("仅提醒"))] {
            let item = NSMenuItem(title: label, action: #selector(Coordinator.selectStyle(_:)), keyEquivalent: "")
            item.target = context.coordinator
            item.representedObject = style.rawValue
            item.state = snapshot.style == style ? .on : .off
            restMenu.addItem(item)
        }
        restItem.submenu = restMenu
        menu.addItem(restItem)
        button.menu = menu
        button.sizeToFit()
        button.invalidateIntrinsicContentSize()
    }

    private func section(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    struct Snapshot: Equatable {
        let tracking: TrackingMode
        let style: ReminderStyle
        let theme: AppTheme
        let resting: Bool
    }

    @MainActor final class Coordinator: NSObject {
        let model: AppModel
        var snapshot: Snapshot?
        init(model: AppModel) { self.model = model }
        @objc func selectTracking(_ sender: NSMenuItem) {
            guard let raw = sender.representedObject as? String, let mode = TrackingMode(rawValue: raw) else { return }
            model.change(\.tracking, to: mode)
        }
        @objc func selectStyle(_ sender: NSMenuItem) {
            guard let raw = sender.representedObject as? String, let style = ReminderStyle(rawValue: raw) else { return }
            model.change(\.reminderStyle, to: style)
        }
    }
}
