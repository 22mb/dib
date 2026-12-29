import Foundation
import Testing
@testable import dib

struct SettingsFileTests {
    @Test func missingFileMeansNoSettings() throws {
        #expect(try TemporarySettings().file.load().isEmpty)
    }

    @Test func newestChoiceComesFirstWithoutDuplicates() throws {
        let settings = TemporarySettings()
        for device in [builtIn, usb, builtIn] { try settings.file.prefer(device, for: terminal.id) }
        #expect(try settings.file.load() == [terminal.id: ["built-in", "usb"]])
    }

    @Test func choosingNothingRemovesOnlyThatApp() throws {
        let settings = TemporarySettings([terminal.id: ["usb"], browser.id: ["airpods"]])
        try settings.file.prefer(nil, for: terminal.id)
        #expect(try settings.file.load() == [browser.id: ["airpods"]])
    }

    @Test func ignoresAppsWithoutMicrophones() throws {
        let settings = TemporarySettings([terminal.id: [], browser.id: ["usb"]])
        #expect(try settings.file.load() == [browser.id: ["usb"]])
    }

    @Test func savedFileEndsWithANewline() throws {
        let settings = TemporarySettings()
        try settings.file.prefer(builtIn, for: terminal.id)
        #expect(settings.contents?.hasSuffix("}\n") == true)
    }

    @Test func savingKeepsASymbolicLink() throws {
        let dotfiles = TemporarySettings([terminal.id: ["usb"]])
        let settings = TemporarySettings()
        try FileManager.default.createDirectory(
            at: settings.file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: settings.file.url, withDestinationURL: dotfiles.file.url)
        try settings.file.prefer(builtIn, for: terminal.id)
        #expect(try dotfiles.file.load() == [terminal.id: ["built-in", "usb"]])
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: settings.file.url.path) == dotfiles.file.url.path)
    }

    @Test func brokenFileIsNeverOverwritten() {
        let settings = TemporarySettings()
        settings.write("{ broken")
        #expect(throws: (any Error).self) { try settings.file.prefer(usb, for: terminal.id) }
        #expect(settings.contents == "{ broken")
    }
}
