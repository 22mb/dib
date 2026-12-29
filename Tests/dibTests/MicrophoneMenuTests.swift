import AppKit
import Testing
@testable import dib

struct MicrophoneMenuTests {
    let settings = TemporarySettings([terminal.id: ["built-in"]])
    let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)

    func open(frontmost: App, running: [App] = [terminal, browser]) -> MicrophoneMenu {
        let switcher = Switcher(audio: audio, settingsFile: settings.file, frontmost: frontmost)
        switcher.start()
        let menu = MicrophoneMenu(switcher: switcher, runningApps: { running })
        menu.menuNeedsUpdate(menu.menu)
        return menu
    }
    func item(_ title: String, in menu: NSMenu?) throws -> NSMenuItem {
        try #require(menu?.items.first { $0.title == title })
    }
    func click(_ item: NSMenuItem) throws {
        NSApplication.shared.sendAction(try #require(item.action), to: item.target, from: item)
    }

    @Test func checksTheSettingInEffect() throws {
        let overridden = open(frontmost: terminal).menu
        #expect(try item(terminal.name, in: overridden).state == .on)
        #expect(try item(text("デフォルト", "Default"), in: overridden).state == .off)

        let other = open(frontmost: browser).menu
        #expect(try item(terminal.name, in: other).state == .off)
        #expect(try item(text("デフォルト", "Default"), in: other).state == .on)
    }

    @Test func namesTheMicrophoneOfEverySetting() throws {
        let menu = open(frontmost: terminal).menu
        #expect(try item(terminal.name, in: menu).subtitle == "Built-in")
        #expect(try item(text("デフォルト", "Default"), in: menu).subtitle == "AirPods")
    }

    @Test func choosingAMicrophoneSavesAndSwitches() throws {
        let menu = open(frontmost: terminal)
        try click(item("USB", in: item(terminal.name, in: menu.menu).submenu))
        #expect(audio.input == usb.id)
        #expect(try settings.file.load() == [terminal.id: ["usb", "built-in"]])
    }

    @Test func resettingRemovesTheApp() throws {
        let menu = open(frontmost: terminal)
        try click(item(text("デフォルトに戻す", "Reset to Default"), in: item(terminal.name, in: menu.menu).submenu))
        #expect(try settings.file.load().isEmpty)
        menu.menuNeedsUpdate(menu.menu)
        #expect(!menu.menu.items.contains { $0.title == terminal.name })
    }

    @Test func listsAddableAppsOnlyWhenOpened() throws {
        let menu = open(frontmost: terminal)
        let addable = try #require(item(text("アプリを追加", "Add App"), in: menu.menu).submenu)
        #expect(addable.items.isEmpty)
        menu.menuNeedsUpdate(addable)
        #expect(addable.items.map(\.title) == [browser.name])
    }

    @Test func saysSoWhenNoAppCanBeAdded() throws {
        let menu = open(frontmost: terminal, running: [terminal])
        let addable = try #require(item(text("アプリを追加", "Add App"), in: menu.menu).submenu)
        menu.menuNeedsUpdate(addable)
        #expect(addable.items.map(\.title) == [text("ほかに起動中のアプリはありません", "No Other Running Apps")])
        #expect(addable.items.first?.submenu == nil)
    }

    @Test func canBeReopened() throws {
        let menu = open(frontmost: terminal)
        let first = menu.menu.items.map(\.title)
        menu.menuNeedsUpdate(menu.menu)
        #expect(menu.menu.items.map(\.title) == first)
    }

    @Test func offersTheFileWhenSettingsAreBroken() {
        settings.write("{ broken")
        let titles = open(frontmost: terminal).menu.items.map(\.title)
        #expect(titles.contains(text("設定ファイルをFinderに表示", "Show Settings File in Finder")))
        #expect(!titles.contains(text("デフォルト", "Default")))
    }

    @Test func statusComesFirstAndIsReachableByKeyboard() throws {
        let status = try #require(open(frontmost: terminal).menu.items.first)
        #expect(status.title.contains("Built-in"))
        #expect(status.subtitle == terminal.name)
        #expect(status.action != nil)
    }

    @Test func statusTellsWhichAppIsRecording() throws {
        audio.startRecording(10, by: browser)
        let subtitle = try #require(open(frontmost: terminal).menu.items.first?.subtitle)
        #expect(subtitle.contains(browser.name))
        #expect(subtitle != browser.name)
    }

    @Test func statusShowsWhySwitchingFailed() {
        audio.refusesSwitching = true
        #expect(open(frontmost: browser).menu.items.first?.subtitle?.contains("AirPods") == true)
    }

    @Test func marksAChosenMicrophoneThatIsNotConnected() throws {
        audio.disconnect(builtIn)
        let row = try item(terminal.name, in: open(frontmost: terminal).menu)
        #expect(row.subtitle?.hasPrefix("AirPods") == true)
        #expect(row.subtitle != "AirPods")
        #expect(row.submenu?.items.allSatisfy { $0.state == .off } == true)
    }

    @Test func canResetWithoutAnyMicrophone() throws {
        for device in [builtIn, airPods, usb] { audio.disconnect(device) }
        let row = try item(terminal.name, in: open(frontmost: terminal).menu)
        #expect(throws: Never.self) { try item(text("デフォルトに戻す", "Reset to Default"), in: row.submenu) }
    }

    @Test func everyAppRowHasAnIcon() throws {
        let menu = open(frontmost: terminal).menu
        #expect(try item(terminal.name, in: menu).image != nil)
        #expect(try item(text("アプリを追加", "Add App"), in: menu).image != nil)
    }
}
