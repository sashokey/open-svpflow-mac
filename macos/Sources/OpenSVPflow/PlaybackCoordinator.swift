import Foundation
import Observation
import OpenSVPflowCore

@MainActor
@Observable
final class PlaybackCoordinator {
    private(set) var status: PlaybackStatus?
    private(set) var stream: StreamPlayback?
    private(set) var generation = 0
    private var controlTask: Task<Void, Never>?
    private var polling: Task<Void, Never>?

    var controlling: Bool { controlTask != nil }

    func receive(_ result: JSONValue) {
        let status = result["status"]?.string ?? "idle"
        if result["output"]?.string == "hls", let playback = result["playback"] {
            stream = StreamPlayback(playback)
        } else if status != "ask" && status != "queued" {
            stream = nil
        }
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

    func control(_ action: String, value: JSONValue, using client: BackendClient,
                 completion: @escaping (Result<JSONValue, Error>) -> Void) {
        guard stream != nil, !controlling else { return }
        invalidateStatus()
        controlTask = Task {
            defer { controlTask = nil }
            let request = JSONValue.object(["action": .string(action), "value": value])
            do {
                let response = try await client.call("stream-control", request: request)
                completion(.success(response))
            } catch {
                completion(.failure(error))
            }
        }
    }

    func waitForControl() async {
        await controlTask?.value
    }

    func startPolling(_ refresh: @escaping @MainActor () async -> Void) {
        polling?.cancel()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                let delay = self?.stream == nil ? Duration.seconds(2) : .milliseconds(500)
                do { try await Task.sleep(for: delay) }
                catch { break }
                guard self != nil else { break }
                await refresh()
            }
        }
    }
}
