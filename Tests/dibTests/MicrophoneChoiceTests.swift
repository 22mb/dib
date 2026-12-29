import Testing
@testable import dib

struct MicrophoneChoiceTests {
    @Test func prefersBluetoothThenBuiltInThenAnything() {
        #expect(microphone(for: terminal.id, in: [usb, builtIn, airPods], settings: [:]) == airPods)
        #expect(microphone(for: terminal.id, in: [usb, builtIn], settings: [:]) == builtIn)
        #expect(microphone(for: terminal.id, in: [usb], settings: [:]) == usb)
        #expect(microphone(for: terminal.id, in: [], settings: [:]) == nil)
    }

    @Test func appSettingBeatsDefaultSetting() {
        let settings = [terminal.id: ["built-in"], defaultKey: ["usb"]]
        #expect(microphone(for: terminal.id, in: [airPods, builtIn, usb], settings: settings) == builtIn)
        #expect(microphone(for: browser.id, in: [airPods, builtIn, usb], settings: settings) == usb)
    }

    @Test func fallsBackWhenPreferredIsNotConnected() {
        let settings = [terminal.id: ["usb", "built-in"], defaultKey: ["airpods"]]
        #expect(microphone(for: terminal.id, in: [airPods, builtIn], settings: settings) == builtIn)
        #expect(microphone(for: terminal.id, in: [airPods], settings: settings) == airPods)
        #expect(microphone(for: terminal.id, in: [builtIn], settings: [terminal.id: ["usb"]]) == builtIn)
    }
}
