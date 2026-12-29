import AppKit
import UniformTypeIdentifiers

let menuIconSize = NSSize(width: 20, height: 20)

struct App: Equatable {
    let id: String
    let name: String

    private var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }
    var icon: NSImage {
        let icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            ?? NSWorkspace.shared.icon(for: .applicationBundle)
        icon.size = menuIconSize
        return icon
    }

    init(id: String) {
        self.id = id
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        name = url.map { FileManager.default.displayName(atPath: $0.path) } ?? id
    }

    init?(_ app: NSRunningApplication?) {
        guard let app, let id = app.bundleIdentifier else { return nil }
        let appearsInDock = app.activationPolicy == .regular
        guard appearsInDock else { return nil }
        self.id = id
        name = app.localizedName ?? id
    }
}

// Chrome and Safari record in helper processes, and no public API links those to the app.
let responsiblePID: (pid_t) -> pid_t = {
    typealias Function = @convention(c) (pid_t) -> pid_t
    let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2)
    guard let symbol = dlsym(defaultHandle, "responsibility_get_pid_responsible_for_pid") else { return { $0 } }
    return unsafeBitCast(symbol, to: Function.self)
}()
