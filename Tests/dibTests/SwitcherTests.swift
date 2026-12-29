import CoreAudio
import Testing
@testable import dib

struct SwitcherTests {
    let settings = TemporarySettings([terminal.id: ["built-in"], recorder.id: ["usb"]])

    func start(_ audio: FakeAudio, frontmost: App? = terminal, pause: Double = 0) -> Switcher {
        let switcher = Switcher(
            audio: audio, settingsFile: settings.file, frontmost: frontmost, longestPauseWhileSwitching: pause)
        switcher.start()
        return switcher
    }

    func eventually(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<200 where !condition() { try await Task.sleep(for: .milliseconds(5)) }
        return condition()
    }

    @Test func switchesWhenAnAppComesToTheFront() {
        let audio = FakeAudio([builtIn, airPods, usb], input: airPods)
        let switcher = start(audio)
        #expect(audio.input == builtIn.id)
        switcher.activate(browser)
        #expect(audio.input == airPods.id)
        switcher.activate(terminal)
        #expect(audio.switches == ["Built-in", "AirPods", "Built-in"])
    }

    @Test func leavesTheInputAloneWhenItIsAlreadyRight() {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio)
        switcher.activate(terminal)
        #expect(audio.switches.isEmpty)
    }

    @Test(arguments: [false, true])
    func takesTheInputBackWhenAirPodsConnect(announcingInputFirst: Bool) {
        let audio = FakeAudio([builtIn], input: builtIn)
        let switcher = start(audio)
        audio.connect(airPods, announcingInputFirst: announcingInputFirst)
        #expect(audio.input == builtIn.id)
        #expect(audio.switches == ["Built-in"])
        #expect(switcher.currentDevice == builtIn)
    }

    @Test(arguments: [false, true])
    func keepsNewlyConnectedAirPodsForOtherApps(announcingInputFirst: Bool) {
        let audio = FakeAudio([builtIn], input: builtIn)
        let switcher = start(audio, frontmost: browser)
        audio.connect(airPods, announcingInputFirst: announcingInputFirst)
        #expect(audio.switches.isEmpty)
        #expect(switcher.currentDevice == airPods)
    }

    @Test func followsThePreferredMicrophoneAsItComesAndGoes() {
        let audio = FakeAudio([builtIn, usb], input: usb)
        _ = start(audio, frontmost: recorder)
        audio.disconnect(usb)
        #expect(audio.input == builtIn.id)
        audio.connect(airPods)
        #expect(audio.input == airPods.id)
        audio.connect(usb)
        #expect(audio.input == usb.id)
    }

    @Test(arguments: [false, true])
    func neverTriesAMicrophoneThatWasJustUnplugged(announcingInputFirst: Bool) {
        let audio = FakeAudio([builtIn, airPods], input: airPods)
        let switcher = start(audio, frontmost: browser)
        audio.disconnect(airPods, announcingInputFirst: announcingInputFirst)
        #expect(audio.input == builtIn.id)
        #expect(audio.switches.isEmpty)
        #expect(switcher.problem == nil)
    }

    @Test func givesUpWhenAnotherAppAlsoPinsTheInput() {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio)
        audio.rival = airPods
        audio.changeInput(to: airPods)
        #expect(audio.switches.count == 5)
        #expect(switcher.problem != nil)

        audio.rival = nil
        switcher.activate(terminal)
        #expect(audio.input == builtIn.id)
        #expect(switcher.problem == nil)
    }

    @Test func undoesChangesMadeElsewhere() {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        _ = start(audio)
        audio.changeInput(to: airPods)
        #expect(audio.input == builtIn.id)
    }

    @Test func triesOnceWhenTheSystemRefuses() {
        let audio = FakeAudio([builtIn, airPods], input: airPods)
        audio.refusesSwitching = true
        let switcher = start(audio)
        #expect(audio.switches == ["Built-in"])
        #expect(audio.input == airPods.id)
        #expect(switcher.problem?.contains("Built-in") == true)

        audio.refusesSwitching = false
        switcher.activate(terminal)
        #expect(switcher.problem == nil)
    }

    @Test func usesTheDefaultBeforeAnyAppComesToTheFront() throws {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio, frontmost: nil)
        #expect(audio.input == airPods.id)
        try switcher.choose(usb, for: defaultKey)
        #expect(audio.input == usb.id)
    }

    @Test func switchesToAChosenMicrophoneThatWasNeverAnnounced() throws {
        let audio = FakeAudio([builtIn], input: builtIn)
        let switcher = start(audio)
        audio.connectSilently(usb)
        try switcher.choose(usb, for: terminal.id)
        #expect(audio.input == usb.id)
    }

    @Test func survivesHavingNoMicrophone() {
        let audio = FakeAudio([], input: nil)
        let switcher = start(audio)
        #expect(audio.switches.isEmpty)
        #expect(switcher.currentDevice == nil)
    }

    @Test func staysPutWhileRecording() async throws {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio)
        audio.startRecording(10, by: terminal)
        switcher.activate(browser)
        audio.startRecording(11, by: recorder)
        #expect(switcher.isRecording)
        #expect(audio.switches.isEmpty)

        audio.stopRecording(10)
        #expect(try await eventually { audio.input == usb.id })
        audio.stopRecording(11)
        #expect(try await eventually { audio.input == airPods.id })
        #expect(!switcher.isRecording)
    }

    @Test func followsAnAppRecordingInTheBackground() {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio)
        audio.startRecording(10, by: recorder)
        #expect(audio.input == usb.id)
        #expect(switcher.decidingApp == recorder)
    }

    @Test func givesUnidentifiedRecordingsToTheAppInFront() {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio)
        audio.startRecording(10, by: nil)
        switcher.activate(browser)
        #expect(switcher.decidingApp == terminal)
        #expect(audio.input == builtIn.id)
    }

    @Test func ignoresTheShortPauseWhileAnAppSwitchesDevices() async throws {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio, pause: 0.05)
        audio.startRecording(10, by: terminal)
        switcher.activate(browser)
        audio.stopRecording(10)
        audio.startRecording(10, by: terminal)
        try await Task.sleep(for: .milliseconds(150))
        #expect(switcher.isRecording)
        #expect(audio.switches.isEmpty)
    }

    @Test func measuresEveryPauseFromItsOwnStart() async throws {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio, pause: 0.4)
        audio.startRecording(10, by: terminal)
        switcher.activate(browser)
        audio.stopRecording(10)
        audio.startRecording(10, by: terminal)
        try await Task.sleep(for: .milliseconds(250))
        audio.stopRecording(10)
        try await Task.sleep(for: .milliseconds(250))
        #expect(switcher.isRecording)
        #expect(try await eventually { !switcher.isRecording })
    }

    @Test func endsTheRecordingWhenItsProcessQuits() {
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio)
        audio.startRecording(10, by: terminal)
        switcher.activate(browser)
        audio.quitProcess(10)
        #expect(!switcher.isRecording)
        #expect(audio.input == airPods.id)
    }

    @Test func noticesRecordingsThatStartedBeforeLaunch() {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        audio.startRecording(10, by: recorder)
        #expect(start(audio).decidingApp == recorder)
        #expect(audio.input == usb.id)
    }

    @Test func appliesAChoiceImmediately() throws {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio)
        try switcher.choose(usb, for: terminal.id)
        #expect(audio.input == usb.id)
        try switcher.choose(nil, for: terminal.id)
        #expect(audio.input == airPods.id)
    }

    @Test func fallsBackToDefaultsWhenSettingsAreBroken() {
        settings.write("{ broken")
        let audio = FakeAudio([builtIn, airPods], input: builtIn)
        let switcher = start(audio)
        #expect(audio.input == airPods.id)
        #expect(settings.contents == "{ broken")
        #expect(switcher.problem != nil)
    }

    @Test func picksUpSettingsEditedByHand() {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio)
        settings.write(#"{"test.terminal": ["usb"]}"#)
        switcher.activate(terminal)
        #expect(audio.input == usb.id)
    }

    @Test func doesNotReadTheDeviceListAgainOnEveryAppSwitch() {
        let audio = FakeAudio([builtIn, airPods, usb], input: builtIn)
        let switcher = start(audio)
        let readsAtStart = audio.deviceReads
        for app in [browser, terminal, recorder, terminal] {
            switcher.activate(app)
            audio.deliver()
        }
        #expect(audio.deviceReads == readsAtStart)
    }
}
