import CoreAudio
import Foundation

final class Switcher {
    let audio: any AudioHardware
    let settingsFile: SettingsFile
    var onApply: () -> Void = {}
    private(set) var problem: String?

    var decidingApp: App? { recordingsInStartOrder.first?.app ?? frontmost }
    var isRecording: Bool { !recordingsInStartOrder.isEmpty }
    var appStatus: String? {
        decidingApp.map { isRecording ? text("\($0.name)（録音中）", "\($0.name) (Recording)") : $0.name }
    }
    var currentDevice: Device? {
        let id = audio.defaultInput()
        return devices.first { $0.id == id }
    }

    private var frontmost: App?
    private var devices: [Device] = []
    private var recordingsInStartOrder: [(process: AudioObjectID, app: App?)] = []
    private var watched: Set<AudioObjectID> = []
    private var pauses: [AudioObjectID: DispatchWorkItem] = [:]
    private let longestPauseWhileSwitching: TimeInterval
    private var wantedInput: AudioDeviceID?
    private var takeovers: [Date] = []
    private let mostTakeoversInARow = 5
    private let longestGapInARow: TimeInterval = 10

    init(
        audio: any AudioHardware, settingsFile: SettingsFile, frontmost: App?,
        longestPauseWhileSwitching: TimeInterval = 1
    ) {
        self.audio = audio
        self.settingsFile = settingsFile
        self.frontmost = frontmost
        self.longestPauseWhileSwitching = longestPauseWhileSwitching
    }

    func start() {
        audio.observe(.defaultInput) {
            let isAlreadyRight = self.audio.defaultInput() == self.wantedInput
            guard !isAlreadyRight else { return self.onApply() }
            // This can arrive before `.devices` when a device connects or disconnects.
            self.devices = self.audio.inputDevices()
            self.takeInputBack()
        }
        audio.observe(.devices) {
            self.devices = self.audio.inputDevices()
            self.apply()
        }
        audio.observe(.processes) { self.updateProcesses() }
        devices = audio.inputDevices()
        updateProcesses()
        apply()
    }

    func activate(_ app: App) {
        frontmost = app
        apply()
    }

    func choose(_ device: Device?, for key: BundleID) throws {
        try settingsFile.prefer(device, for: key)
        devices = audio.inputDevices()
        apply()
    }

    private func takeInputBack() {
        if let last = takeovers.last, -last.timeIntervalSinceNow > longestGapInARow { takeovers = [] }
        // Another app that also pins the input would trade changes with dib forever.
        guard takeovers.count < mostTakeoversInARow else {
            problem = text("ほかのアプリがマイクを変え続けています", "Another App Keeps Changing the Microphone")
            onApply()
            return
        }
        if apply() { takeovers.append(.now) }
    }

    private func updateProcesses() {
        let processes = audio.processes()
        let new = processes.subtracting(watched)
        watched = processes
        if recordingsInStartOrder.contains(where: { !processes.contains($0.process) }) {
            recordingsInStartOrder.removeAll { !processes.contains($0.process) }
            apply()
        }
        for process in new {
            audio.observe(.recording(process)) { self.updateRecording(process) }
            updateRecording(process)
        }
    }

    private func updateRecording(_ process: AudioObjectID) {
        pauses.removeValue(forKey: process)?.cancel()
        let isKnown = recordingsInStartOrder.contains { $0.process == process }
        if audio.isUsingMicrophone(process) {
            guard !isKnown else { return }
            recordingsInStartOrder.append((process, audio.owner(of: process) ?? frontmost))
            apply()
        } else if isKnown {
            let end = DispatchWorkItem {
                self.pauses[process] = nil
                self.recordingsInStartOrder.removeAll { $0.process == process }
                self.apply()
            }
            pauses[process] = end
            DispatchQueue.main.asyncAfter(deadline: .now() + longestPauseWhileSwitching, execute: end)
        }
    }

    @discardableResult
    private func apply() -> Bool {
        defer { onApply() }
        let current = currentDevice
        var settings = Settings()
        problem = nil
        do { settings = try settingsFile.load() } catch {
            problem = text("設定ファイルを読み込めません", "Can’t Read Settings File")
            NSLog("%@", settingsFile.readFailure(error))
        }
        let target = microphone(for: decidingApp?.id ?? defaultKey, in: devices, settings: settings)
        wantedInput = target?.id
        guard let target, target.id != current?.id else { return false }
        let hasSwitched = audio.setDefaultInput(target)
        NSLog("%@", "\(appStatus ?? text("デフォルト", "Default")): \(current?.name ?? noMicrophone) → \(target.name)")
        if !hasSwitched {
            let failure = text("\(target.name)に切り替えられません", "Can’t Switch to \(target.name)")
            problem = failure
            NSLog("%@", failure)
        }
        return hasSwitched
    }
}
