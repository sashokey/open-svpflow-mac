import Foundation
import PackagePlugin

@main
struct SwiftPolicy: BuildToolPlugin {
    private let xcrun = URL(fileURLWithPath: "/usr/bin/xcrun")

    func createBuildCommands(context: PluginContext, target: any Target) throws -> [Command] {
        let root = context.package.directoryURL
        let work = context.pluginWorkDirectoryURL
        let script = root.appending(path: "Tools/CheckSwift.swift")
        let plugin = root.appending(path: "Plugins/SwiftPolicy/Plugin.swift")
        let output = work.appending(path: "SwiftPolicy.swift")
        let sources = context.package.targets.flatMap { target in
            target.sourceModule?.sourceFiles(withSuffix: "swift").map(\.url) ?? []
        }
        let libraries = try swiftLibraries()
        let host = libraries.appending(path: "host").path
        let pluginAPI = libraries.appending(path: "pm/PluginAPI").path
        let inputs = [script, plugin] + sources
        return [.buildCommand(
            displayName: "Checking Swift policy",
            executable: xcrun,
            arguments: ["swift", "-swift-version", "6", "-strict-memory-safety", "-strict-concurrency=complete",
                        "-Xfrontend", "-require-explicit-sendable", "-Xfrontend", "-enforce-exclusivity=checked",
                        "-enable-upcoming-feature", "ExistentialAny", "-warnings-as-errors", "-I", host, "-L", host,
                        "-module-cache-path", work.appending(path: "Modules").path,
                        script.path, root.path, output.path, pluginAPI, plugin.path] + sources.map(\.path),
            inputFiles: inputs + [root.appending(path: "Package.swift"), root.appending(path: "SwiftExceptions.json")],
            outputFiles: [output]
        )]
    }

    private func swiftLibraries() throws -> URL {
        let process = Process()
        let output = Pipe()
        process.executableURL = xcrun
        process.arguments = ["--find", "swiftc"]
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let path = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
        guard process.terminationStatus == 0, path.hasPrefix("/"), path.hasSuffix("/bin/swiftc") else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "xcrun could not locate swiftc"])
        }
        return URL(fileURLWithPath: path).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "lib/swift")
    }
}
