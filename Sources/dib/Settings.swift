import Foundation

typealias BundleID = String
typealias DeviceUID = String
typealias Settings = [BundleID: [DeviceUID]]

let defaultKey = "default"

struct SettingsFile {
    var url = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/dib/apps.json")

    func load() throws -> Settings {
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        return try JSONDecoder().decode(Settings.self, from: Data(contentsOf: url)).filter { !$0.value.isEmpty }
    }

    func prefer(_ device: Device?, for key: BundleID) throws {
        var settings = try load()
        settings[key] = device.map { device in [device.uid] + (settings[key] ?? []).filter { $0 != device.uid } }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let contents = try encoder.encode(settings) + Data("\n".utf8)
        // An atomic write to a symbolic link would replace the link instead of the file it points to.
        try contents.write(to: url.resolvingSymlinksInPath(), options: .atomic)
    }

    func readFailure(_ error: any Error) -> String {
        text("\(url.path) を読み込めません: \(error)", "Can’t read \(url.path): \(error)")
    }
}

func microphone(for key: BundleID, in devices: [Device], settings: Settings) -> Device? {
    let preferred = (settings[key] ?? []) + (settings[defaultKey] ?? [])
    for uid in preferred {
        if let device = devices.first(where: { $0.uid == uid }) { return device }
    }
    return devices.first(where: \.isHeadset) ?? devices.first(where: \.isBuiltIn) ?? devices.first
}
