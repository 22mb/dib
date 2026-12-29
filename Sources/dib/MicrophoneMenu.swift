import AppKit

final class MicrophoneMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let addableApps = NSMenu()
    private let switcher: Switcher
    private let runningApps: () -> [App]

    init(
        switcher: Switcher,
        runningApps: @escaping () -> [App] = { NSWorkspace.shared.runningApplications.compactMap { App($0) } }
    ) {
        self.switcher = switcher
        self.runningApps = runningApps
        super.init()
        menu.delegate = self
        addableApps.delegate = self
    }

    func menuNeedsUpdate(_ opening: NSMenu) {
        opening.removeAllItems()  // addableApps can’t move to a new item until the old one is gone
        opening.items = opening === addableApps ? itemsForAddableApps() : items()
    }

    private func items() -> [NSMenuItem] {
        let quit = NSMenuItem(
            title: text("dibを終了", "Quit dib"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let settings: Settings
        do { settings = try switcher.settingsFile.load() } catch {
            let showFile = row(text("設定ファイルをFinderに表示", "Show Settings File in Finder")) {
                [url = switcher.settingsFile.url] in NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            showFile.subtitle = text("設定ファイルを読み込めません", "Can’t Read Settings File")
            return [statusRow(), .separator(), showFile, .separator(), quit]
        }
        let devices = switcher.audio.inputDevices()
        let app = switcher.decidingApp

        func setting(_ title: String, _ key: BundleID, icon: NSImage?, isOn: Bool) -> NSMenuItem {
            let chosen = settings[key]?.first
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let name = microphone(for: key, in: devices, settings: settings)?.name ?? noMicrophone
            let isChosenMissing = chosen != nil && !devices.contains { $0.uid == chosen }
            item.subtitle = name + (isChosenMissing ? text("（選択したマイクは未接続）", " (Selected Microphone Not Connected)") : "")
            item.image = icon
            item.state = isOn ? .on : .off
            item.submenu = choices(for: key, chosen: chosen, in: devices)
            return item
        }
        let isOverridden = app.map { settings[$0.id] != nil } ?? false
        let overrides = settings.keys.filter { $0 != defaultKey }.map(App.init(id:)).sorted(by: byName)
        let add = NSMenuItem(title: text("アプリを追加", "Add App"), action: nil, keyEquivalent: "")
        add.image = plusIcon()
        add.submenu = addableApps
        return [
            statusRow(),
            .separator(),
            setting(text("デフォルト", "Default"), defaultKey, icon: nil, isOn: !isOverridden),
            .sectionHeader(title: text("アプリごとの設定", "Microphone by App")),
        ]
            + overrides.map { setting($0.name, $0.id, icon: $0.icon, isOn: $0.id == app?.id) }
            + [add, .separator(), quit]
    }

    private func statusRow() -> NSMenuItem {
        let status = row(switcher.microphoneStatus) {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension?input")!)
        }
        status.subtitle = switcher.problem ?? switcher.appStatus
        status.toolTip = text("“サウンド”設定を開く", "Open Sound Settings")
        return status
    }

    private func itemsForAddableApps() -> [NSMenuItem] {
        let settings = (try? switcher.settingsFile.load()) ?? [:]
        let devices = switcher.audio.inputDevices()
        let apps = runningApps().filter { settings[$0.id] == nil }
        guard !apps.isEmpty else {
            return [NSMenuItem(
                title: text("ほかに起動中のアプリはありません", "No Other Running Apps"), action: nil, keyEquivalent: "")]
        }
        return apps.sorted(by: byName).map { app in
            let item = NSMenuItem(title: app.name, action: nil, keyEquivalent: "")
            item.image = app.icon
            item.submenu = choices(for: app.id, chosen: nil, in: devices)
            return item
        }
    }

    private func choices(for key: BundleID, chosen: DeviceUID?, in devices: [Device]) -> NSMenu {
        let menu = NSMenu()
        if key == defaultKey {
            menu.addItem(choice(
                text("Bluetoothマイクを優先", "Prefer Bluetooth Microphone"), isOn: chosen == nil, nil, for: key))
            menu.addItem(.separator())
        }
        for device in devices {
            menu.addItem(choice(device.name, isOn: device.uid == chosen, device, for: key))
        }
        if key != defaultKey, chosen != nil {
            menu.addItem(.separator())
            menu.addItem(choice(text("デフォルトに戻す", "Reset to Default"), nil, for: key))
        }
        return menu
    }

    private func choice(_ title: String, isOn: Bool = false, _ device: Device?, for key: BundleID) -> NSMenuItem {
        row(title, isOn: isOn) { [switcher] in
            do { try switcher.choose(device, for: key) } catch {
                NSLog("%@", "\(error)")
                let alert = NSAlert(error: error)
                alert.messageText = text("設定を保存できませんでした", "Can’t Save Settings")
                alert.informativeText = error.localizedDescription
                NSApplication.shared.activate()
                alert.runModal()
                giveFocusBack()
            }
        }
    }
}

extension Switcher {
    var microphoneStatus: String { text("マイク: ", "Microphone: ") + (currentDevice?.name ?? noMicrophone) }
    var status: String { [microphoneStatus, problem ?? appStatus].compactMap(\.self).joined(separator: "\n") }
}

private func plusIcon() -> NSImage {
    let icon = NSImage(size: menuIconSize, flipped: false) { bounds in
        guard let plus = NSImage(systemSymbolName: "plus", accessibilityDescription: nil) else { return false }
        plus.draw(at: NSPoint(x: bounds.midX - plus.size.width / 2, y: bounds.midY - plus.size.height / 2),
                  from: .zero, operation: .sourceOver, fraction: 1)
        return true
    }
    icon.isTemplate = true
    return icon
}

private func byName(_ a: App, _ b: App) -> Bool { a.name.localizedCompare(b.name) == .orderedAscending }

private final class ClosureTarget: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func run() { handler() }
}

private func row(_ title: String, isOn: Bool = false, _ handler: @escaping () -> Void) -> NSMenuItem {
    let action = ClosureTarget(handler)
    let item = NSMenuItem(title: title, action: #selector(ClosureTarget.run), keyEquivalent: "")
    item.target = action
    item.representedObject = action  // target is a weak reference
    item.state = isOn ? .on : .off
    return item
}
