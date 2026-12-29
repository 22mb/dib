import Testing
@testable import dib

struct CoreAudioHardwareTests {
    let audio = CoreAudioHardware()

    @Test func describesEveryConnectedMicrophone() {
        for device in audio.inputDevices() {
            #expect(!device.uid.isEmpty)
            #expect(!device.name.isEmpty)
        }
    }

    @Test func listsTheCurrentInput() {
        let devices = audio.inputDevices()
        #expect(devices.isEmpty || devices.contains { $0.id == audio.defaultInput() })
    }
}
