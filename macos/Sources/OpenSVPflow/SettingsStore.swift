import Foundation
import Observation
import OpenSVPflowCore

@MainActor
@Observable
final class SettingsStore {
    private struct Edit {
        let path: String?
        let deadline = ContinuousClock.now.advanced(by: .milliseconds(250))
    }

    private(set) var document: JSONValue
    private(set) var hasUnsavedChanges = false
    private var accepted: JSONValue
    private var pending: Edit?
    private var saveTask: Task<Void, Never>?
    var saving: Bool { saveTask != nil }

    init(document: JSONValue = .object([:])) {
        self.document = document
        accepted = document
    }

    func edit(_ snapshot: JSONValue, path: String?, using client: BackendClient, onFailure: @escaping (String) -> Void) {
        document = snapshot
        hasUnsavedChanges = true
        pending = Edit(path: path)
        guard saveTask == nil else { return }
        saveTask = Task {
            defer { saveTask = nil }
            while let edit = pending {
                if ContinuousClock.now < edit.deadline {
                    try? await Task.sleep(until: edit.deadline, clock: .continuous)
                    continue
                }
                pending = nil
                do {
                    accepted = try await save(edit, using: client)
                    if pending == nil {
                        document = accepted
                        hasUnsavedChanges = false
                    }
                } catch {
                    if pending == nil { onFailure(error.localizedDescription) }
                }
            }
        }
    }

    func flush() async -> Bool {
        while let saveTask { await saveTask.value }
        return !hasUnsavedChanges
    }

    private func save(_ edit: Edit, using client: BackendClient) async throws -> JSONValue {
        var candidate = document
        while true {
            do {
                let result = try await client.call("settings-save", request: .object(["document": candidate]))
                guard let saved = result["document"] else {
                    throw ProcessFailure.backend("The settings document is missing.")
                }
                return saved
            } catch {
                guard case ProcessFailure.invalidSetting(let path, _) = error,
                      path != edit.path, isHiddenDraft(path, in: candidate),
                      let previous = accepted.value(at: path), previous != candidate.value(at: path) else {
                    throw error
                }
                try candidate.set(previous, at: path)
            }
        }
    }

    private func isHiddenDraft(_ path: String, in candidate: JSONValue) -> Bool {
        if path == "stream.kodi_host" { return candidate.value(at: "stream.output") == .string("mpv") }
        guard let rate = FrameRateSetting(rawValue: path) else { return false }
        return !rate.isVisible(in: candidate)
    }
}
