// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "OpenSVPflow",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "OpenSVPflow", targets: ["OpenSVPflow"])],
    targets: [
        .target(name: "OpenSVPflowCore", plugins: [.plugin(name: "SwiftPolicy")]),
        .executableTarget(name: "OpenSVPflow", dependencies: ["OpenSVPflowCore"]),
        .testTarget(name: "OpenSVPflowCoreTests", dependencies: ["OpenSVPflowCore"]),
        .testTarget(name: "OpenSVPflowUITests", dependencies: ["OpenSVPflow", "OpenSVPflowCore"]),
        .plugin(name: "SwiftPolicy", capability: .buildTool())
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where target.type != .plugin {
    target.swiftSettings = (target.swiftSettings ?? []) + [
        .strictMemorySafety(), .treatAllWarnings(as: .error), .enableUpcomingFeature("ExistentialAny"),
        .unsafeFlags(["-strict-concurrency=complete", "-require-explicit-sendable", "-enforce-exclusivity=checked"])
    ]
}
