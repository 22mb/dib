import AppKit

let settingsFile = SettingsFile()

func list() {
    let audio = CoreAudioHardware()
    let devices = audio.inputDevices()
    let current = audio.defaultInput()
    for device in devices { print("\(device.id == current ? "*" : " ") \(device.name)") }
    let settings: Settings
    do { settings = try settingsFile.load() } catch { fail(settingsFile.readFailure(error)) }
    func names(_ uids: [String]) -> String {
        uids.map { uid in
            devices.first { $0.uid == uid }?.name ?? text("\(uid)（未接続）", "\(uid) (not connected)")
        }.joined(separator: " > ")
    }
    let automatic = text("Bluetooth マイク > 内蔵マイク", "Bluetooth microphone > Built-in microphone")
    print("\n" + text("デフォルト", "Default") + ": \(settings[defaultKey].map(names) ?? automatic)")
    for (id, uids) in settings.sorted(by: { $0.key < $1.key }) where id != defaultKey {
        print("\(App(id: id).name): \(names(uids))")
    }
}

func run() {
    let switcher = Switcher(
        audio: CoreAudioHardware(), settingsFile: settingsFile, frontmost: App(NSWorkspace.shared.frontmostApplication))
    let menuBar = MenuBar(switcher: switcher)
    switcher.onApply = menuBar.refresh
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.delegate = menuBar
    NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { note in
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        MainActor.assumeIsolated { App(app).map(switcher.activate) }
    }
    NSLog("%@", text("監視を開始", "Started"))
    switcher.start()
    withExtendedLifetime(menuBar) { NSApplication.shared.run() }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("dib: \(message)\n".utf8))
    exit(1)
}

let usage = text("""
    使い方
      dib              マイクの一覧（* が現在のマイク）とアプリごとの設定を表示
      dib --version    バージョンを表示
    アプリごとのマイクはメニューバーから設定します。
    設定: \(settingsFile.url.path)
    """, """
    Usage
      dib              List microphones (* marks the current microphone) and app settings
      dib --version    Show the installed version
    Set the microphone for each app from the menu bar.
    Settings: \(settingsFile.url.path)
    """)

switch CommandLine.arguments.dropFirst().first {
case "list": list()
case "--version": print("dib \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "")")
case nil:
    run()
case "--help", "-h", "help": print(usage)
default: fail(usage)
}
