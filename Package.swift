// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "dib",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "dib", swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "dibTests", dependencies: ["dib"], swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
