import AppKit
import CoreAudio

let system = AudioObjectID(kAudioObjectSystemObject)

struct Device: Equatable {
    let id: AudioDeviceID
    let uid: String
    let name: String
    let transport: UInt32

    var isBuiltIn: Bool { transport == kAudioDeviceTransportTypeBuiltIn }
    var isHeadset: Bool {
        transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }
}

func address(
    _ selector: AudioObjectPropertySelector,
    _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

func byteCount(_ id: AudioObjectID, _ property: AudioObjectPropertyAddress) -> UInt32 {
    var property = property
    var size: UInt32 = 0
    return AudioObjectGetPropertyDataSize(id, &property, 0, nil, &size) == noErr ? size : 0
}

func readUInt32(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
    var property = address(selector)
    var value: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    return AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr ? value : nil
}

func readString(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var property = address(selector)
    var value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr else { return nil }
    return value?.takeRetainedValue() as String?
}

func readObjects(_ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
    var property = address(selector)
    var size = byteCount(system, property)
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &property, 0, nil, &size, &ids) == noErr else { return [] }
    return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
}

enum AudioChange: Hashable {
    case devices, defaultInput, processes
    case recording(AudioObjectID)
}

protocol AudioHardware {
    func inputDevices() -> [Device]
    func defaultInput() -> AudioDeviceID?
    func setDefaultInput(_ device: Device) -> Bool
    func processes() -> Set<AudioObjectID>
    func isUsingMicrophone(_ process: AudioObjectID) -> Bool
    func owner(of process: AudioObjectID) -> App?
    func observe(_ change: AudioChange, _ handler: @escaping () -> Void)
}

private let soundSettingsLevelMeter = "com.apple.Sound-Settings.extension"
private let callAudioDaemon = "com.apple.avconferenced"
private let faceTime = "com.apple.FaceTime"

struct CoreAudioHardware: AudioHardware {
    func inputDevices() -> [Device] {
        readObjects(kAudioHardwarePropertyDevices).compactMap { id in
            guard byteCount(id, address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)) > 0,
                  let uid = readString(id, kAudioDevicePropertyDeviceUID),
                  let name = readString(id, kAudioObjectPropertyName) else { return nil }
            return Device(
                id: id, uid: uid, name: name, transport: readUInt32(id, kAudioDevicePropertyTransportType) ?? 0)
        }
    }

    func defaultInput() -> AudioDeviceID? { readUInt32(system, kAudioHardwarePropertyDefaultInputDevice) }

    func setDefaultInput(_ device: Device) -> Bool {
        var property = address(kAudioHardwarePropertyDefaultInputDevice)
        var id = device.id
        return AudioObjectSetPropertyData(
            system, &property, 0, nil, UInt32(MemoryLayout.size(ofValue: id)), &id) == noErr
    }

    func processes() -> Set<AudioObjectID> { Set(readObjects(kAudioHardwarePropertyProcessObjectList)) }

    func isUsingMicrophone(_ process: AudioObjectID) -> Bool {
        readUInt32(process, kAudioProcessPropertyIsRunningInput) == 1
            && readString(process, kAudioProcessPropertyBundleID) != soundSettingsLevelMeter
    }

    func owner(of process: AudioObjectID) -> App? {
        if readString(process, kAudioProcessPropertyBundleID) == callAudioDaemon { return App(id: faceTime) }
        guard let pid = readUInt32(process, kAudioProcessPropertyPID) else { return nil }
        return App(NSRunningApplication(processIdentifier: responsiblePID(pid_t(pid))))
    }

    func observe(_ change: AudioChange, _ handler: @escaping () -> Void) {
        let id: AudioObjectID
        var property: AudioObjectPropertyAddress
        switch change {
        case .devices: (id, property) = (system, address(kAudioHardwarePropertyDevices))
        case .defaultInput: (id, property) = (system, address(kAudioHardwarePropertyDefaultInputDevice))
        case .processes: (id, property) = (system, address(kAudioHardwarePropertyProcessObjectList))
        case .recording(let process):
            // CoreAudio posts nothing when recording starts or stops, only when the devices in use change.
            (id, property) = (process, address(kAudioProcessPropertyDevices, kAudioObjectPropertyScopeInput))
        }
        let status = AudioObjectAddPropertyListenerBlock(id, &property, .main) { _, _ in
            MainActor.assumeIsolated { handler() }
        }
        guard status != noErr else { return }
        NSLog("%@", text(
            "CoreAudio の通知を登録できません（対象: \(id)、ステータス: \(status)）",
            "Can’t observe CoreAudio (object: \(id), status: \(status))"))
    }
}
