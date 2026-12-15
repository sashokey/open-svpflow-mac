import AppKit
import OpenSVPflowCore

@MainActor
enum PlaybackSetup {
    struct Issue {
        var needsHomebrew = false
        var needsDependencies = true
        let message: String
    }

    struct Ready {
        let client: BackendClient
        let defaults: JSONValue
        let descriptors: [SettingDescriptor]
        let limitations: [String]
        let document: JSONValue
    }

    case unavailable(Issue)
    case ready(Ready)

    static func discover(resources: URL, stateDirectory: URL) async throws -> Self {
        guard RuntimeDiscovery.brew() != nil else {
            return .unavailable(Issue(needsHomebrew: true,
                                      message: "Install Homebrew to prepare the external playback components."))
        }
        guard let python = RuntimeDiscovery.python() else {
            return .unavailable(Issue(message: "Install the external playback components before opening a movie."))
        }
        let client = BackendClient(python: python, resources: resources, stateDirectory: stateDirectory)
        return try await load(using: client)
    }

    static func load(using client: BackendClient) async throws -> Self {
        let check = try await client.call("check", timeout: 90)
        guard check["ready"]?.boolean == true else {
            return .unavailable(Issue(needsHomebrew: check["needs_homebrew"]?.boolean ?? false,
                                      needsDependencies: check["needs_dependencies"]?.boolean ?? true,
                                      message: check["message"]?.string ?? "Some playback components need attention."))
        }
        let description = try await client.call("describe")
        guard let schema = description["description"], let defaults = schema["defaults"] else {
            throw ProcessFailure.backend("The settings description is missing.")
        }
        let descriptors = try schema["fields"]?.array.map(SettingDescriptor.init) ?? []
        let limitations = schema["limitations"]?.array.compactMap(\.string) ?? []
        let settings = try await client.call("settings-get")
        guard let document = settings["document"] else {
            throw ProcessFailure.backend("The settings document is missing.")
        }
        return .ready(Ready(client: client, defaults: defaults, descriptors: descriptors,
                            limitations: limitations, document: document))
    }

    static func install(_ kind: String, resources: URL, stateDirectory: URL,
                        onError: @escaping @MainActor @Sendable (String) -> Void) throws {
        let script = try InstallerTemplate.prepare(kind: kind, resources: resources, stateDirectory: stateDirectory)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([script], withApplicationAt: terminal, configuration: configuration) { _, error in
            if let error { Task { @MainActor in onError(error.localizedDescription) } }
        }
    }
}
