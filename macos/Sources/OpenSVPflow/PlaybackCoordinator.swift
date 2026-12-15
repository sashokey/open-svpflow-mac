import Foundation
import Observation
import OpenSVPflowCore

@MainActor
@Observable
final class PlaybackCoordinator {
    private(set) var status: PlaybackStatus?
    private(set) var generation = 0
    private var polling: Task<Void, Never>?

    func receive(_ result: JSONValue) {
        let status = result["status"]?.string ?? "idle"
        if let reported = result["playback"].flatMap(PlaybackStatus.init) {
            self.status = reported
        } else if status != "ask" && status != "queued" {
            self.status = nil
        }
    }

    func clearStatus() {
        status = nil
    }

    @discardableResult
    func invalidateStatus() -> Int {
        generation &+= 1
        return generation
    }

    func startPolling(_ refresh: @escaping @MainActor () async -> Void) {
        polling?.cancel()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2)) }
                catch { break }
                guard self != nil else { break }
                await refresh()
            }
        }
    }
}
