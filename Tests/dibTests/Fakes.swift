import CoreAudio
import Foundation
@testable import dib

let builtIn = Device(id: 1, uid: "built-in", name: "Built-in", transport: kAudioDeviceTransportTypeBuiltIn)
let airPods = Device(id: 2, uid: "airpods", name: "AirPods", transport: kAudioDeviceTransportTypeBluetooth)
let usb = Device(id: 3, uid: "usb", name: "USB", transport: kAudioDeviceTransportTypeUSB)

let terminal = App(id: "test.terminal")
let browser = App(id: "test.browser")
let recorder = App(id: "test.recorder")

final class FakeAudio: AudioHardware {
    private(set) var connected: [Device]
    private(set) var input: AudioDeviceID?
    private(set) var switches: [String] = []
    private(set) var deviceReads = 0
    var refusesSwitching = false

    private var recordings: [AudioObjectID: App?] = [:]
    private var idleProcesses: Set<AudioObjectID> = []
    private var handlers: [AudioChange: () -> Void] = [:]
    private var undelivered: [AudioChange] = []
    var rival: Device?

    init(_ connected: [Device], input: Device?) {
        self.connected = connected
        self.input = input?.id
    }

    func inputDevices() -> [Device] {
        deviceReads += 1
        return connected
    }
    func defaultInput() -> AudioDeviceID? { input }
    func setDefaultInput(_ device: Device) -> Bool {
        switches.append(device.name)
        guard !refusesSwitching, connected.contains(device) else { return false }
        input = device.id
        undelivered.append(.defaultInput)
        if let rival {
            input = rival.id
            undelivered.append(.defaultInput)
        }
        return true
    }
    func processes() -> Set<AudioObjectID> { idleProcesses.union(recordings.keys) }
    func isUsingMicrophone(_ process: AudioObjectID) -> Bool { recordings.keys.contains(process) }
    func owner(of process: AudioObjectID) -> App? { recordings[process] ?? nil }
    func observe(_ change: AudioChange, _ handler: @escaping () -> Void) { handlers[change] = handler }

    func connect(_ device: Device, announcingInputFirst: Bool = false) {
        connected.append(device)
        input = device.id
        let announcements: [AudioChange] = announcingInputFirst ? [.defaultInput, .devices] : [.devices, .defaultInput]
        announce(announcements)
    }
    func connectSilently(_ device: Device) { connected.append(device) }
    func disconnect(_ device: Device, announcingInputFirst: Bool = false) {
        connected.removeAll { $0 == device }
        if input == device.id { input = connected.first?.id }
        announce(announcingInputFirst ? [.defaultInput, .devices] : [.devices, .defaultInput])
    }
    func changeInput(to device: Device) {
        input = device.id
        announce([.defaultInput])
    }
    func startRecording(_ process: AudioObjectID, by app: App?) {
        let isNew = !processes().contains(process)
        idleProcesses.remove(process)
        recordings[process] = app
        announce([isNew ? .processes : .recording(process)])
    }
    func stopRecording(_ process: AudioObjectID) {
        recordings[process] = nil
        idleProcesses.insert(process)
        announce([.recording(process)])
    }
    func quitProcess(_ process: AudioObjectID) {
        recordings[process] = nil
        idleProcesses.remove(process)
        announce([.processes])
    }

    private func announce(_ changes: [AudioChange]) {
        undelivered += changes
        deliver()
    }
    func deliver() {
        while !undelivered.isEmpty { handlers[undelivered.removeFirst()]?() }
    }
}

final class TemporarySettings {
    let file: SettingsFile
    private nonisolated let folder = URL.temporaryDirectory.appending(path: "dib-\(UUID())")

    init(_ settings: Settings = [:]) {
        file = SettingsFile(url: folder.appending(path: "config/apps.json"))
        guard !settings.isEmpty else { return }
        write(String(decoding: try! JSONEncoder().encode(settings), as: UTF8.self))
    }
    deinit { try? FileManager.default.removeItem(at: folder) }

    var contents: String? { try? String(contentsOf: file.url, encoding: .utf8) }
    func write(_ text: String) {
        try! FileManager.default.createDirectory(
            at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! text.write(to: file.url, atomically: true, encoding: .utf8)
    }
}
