import AppKit
import Observation
import OpenSVPflowCore

enum InterpolationPreset: Hashable {
    case factory, smooth, custom

    func value(for path: String, defaults: JSONValue) -> JSONValue? {
        if self == .smooth {
            switch path {
            case "interpolation.fi_mode": return .number(5)
            case "interpolation.fi_precision": return .number(4)
            case "interpolation.mv_grid": return .number(16)
            case "interpolation.output_bits": return .number(8)
            default: break
            }
        }
        return defaults.value(at: path)
    }
}

@MainActor
@Observable
final class AppModel {
    enum Phase { case checking, setup, ready }
    var phase: Phase = .checking
    var checking = false
    var busy: Bool { openTask != nil }
    var saving: Bool { settings.saving }
    var needsHomebrew = false
    var needsDependencies = false
    var setupMessage = AppText("Checking playback components…")
    var errorMessage: String?
    var showError = false {
        didSet { if oldValue && !showError { restoreUnansweredQuestion() } }
    }
    var showInterpolationFailure = false
    private(set) var interpolationFailure: PlaybackFailure?
    var showAsk = false
    var document: JSONValue {
        get { settings.document }
        set { settings = SettingsStore(document: newValue) }
    }
    var settingsDefaults: JSONValue = .object([:])
    var descriptors: [SettingDescriptor] = []
    var limitations: [String] = []
    var settingsGroup = "Interpolation"
    var revealTargetRate = false
    private let playback = PlaybackCoordinator()
    var playbackStatus: PlaybackStatus? { playback.status }
    var streamPlayback: StreamPlayback? { playback.stream }
    var controllingStream: Bool { playback.controlling }
    var presentation = PlaybackPresentation()
    var performEffect: ((PresentationEffect) -> Void)?
    var showMainWindow: (() -> Void)?
    private var client: BackendClient?
    private var pendingAsk: (id: String?, files: [String])?
    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Bool, Never>?
    private var settings = SettingsStore()
    private var lastSessionError: String?
    private var seenInterpolationFailures: Set<String> = []
    private var queuedInterpolationFailures: [PlaybackFailure] = []
    let resources: URL
    let stateDirectory: URL

    init(resources: URL? = nil, stateDirectory: URL? = nil, backend: BackendClient? = nil) {
        self.resources = resources ?? Bundle.main.resourceURL ?? Bundle.main.bundleURL
        self.stateDirectory = stateDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Open SVPflow", isDirectory: true)
        client = backend
    }

    var playbackActive: Bool { presentation.playbackActive }
    var hasUnsavedChanges: Bool { settings.hasUnsavedChanges }
    var needsClosePreparation: Bool {
        busy || closeTask != nil || hasUnsavedChanges || pendingAsk != nil || streamPlayback != nil || controllingStream
    }
    var openMovieTitle: String { AppText(addsMoviesToKodiQueue ? "Add to Queue…" : "Open File…") }
    var openMoviePrompt: String { AppText(addsMoviesToKodiQueue ? "Add to Queue" : "Open") }

    private var addsMoviesToKodiQueue: Bool {
        streamPlayback != nil && (document.value(at: "preferences.new_files")?.string ?? "append") == "append"
    }

    private var presetFields: [SettingDescriptor] {
        descriptors.filter { $0.group == "Interpolation" }
    }

    var interpolationPreset: InterpolationPreset {
        let fields = presetFields
        guard !fields.isEmpty else { return .custom }
        return [InterpolationPreset.factory, .smooth].first { preset in
            fields.allSatisfy { field in
                guard let actual = document.value(at: field.path),
                      let expected = preset.value(for: field.path, defaults: settingsDefaults) else { return false }
                return field.kind == "text" ? actual.text == expected.text : actual == expected
            }
        } ?? .custom
    }

    var playbackFields: [SettingDescriptor] {
        let streams = FrameRateSetting.stream.isVisible(in: document)
        return descriptors.filter { field in
            if field.group == "Stream" { return streams || field.path == "stream.output" }
            guard field.group == "Playback" else { return false }
            if field.path == "playback.rate" { return !streams }
            if field.path == FrameRateSetting.playback.rawValue { return FrameRateSetting.playback.isVisible(in: document) }
            return true
        }
    }

    func prepare() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        presentation.setReady(false)
        do {
            switch try await PlaybackSetup.discover(resources: resources, stateDirectory: stateDirectory) {
            case .unavailable(let issue):
                phase = .setup
                needsHomebrew = issue.needsHomebrew
                needsDependencies = issue.needsDependencies
                setupMessage = AppDiagnostic(issue.message)
                return
            case .ready(let loaded):
                needsHomebrew = false
                needsDependencies = false
                client = loaded.client
                settingsDefaults = loaded.defaults
                descriptors = loaded.descriptors
                limitations = loaded.limitations
                document = loaded.document
            }
            phase = .ready
            presentation.setReady(true)
            await refreshStatus()
            playback.startPolling { [weak self] in
                guard let self, !self.showAsk else { return }
                await self.refreshStatus()
            }
            openQueuedFiles()
        } catch {
            phase = .setup
            needsHomebrew = false
            needsDependencies = false
            setupMessage = AppDiagnostic(error.localizedDescription)
        }
    }

    func install(_ kind: String) {
        do {
            try PlaybackSetup.install(kind, resources: resources, stateDirectory: stateDirectory) { [weak self] in
                self?.present($0)
            }
            setupMessage = AppText("Complete the installation in Terminal, then return here to check again. Homebrew may update required related packages.")
        } catch { present(error.localizedDescription) }
    }

    func enqueue(_ urls: [URL]) {
        let files = urls.filter(\.isFileURL).map(\.path)
        guard !files.isEmpty, closeTask == nil else { return }
        presentation.enqueue(files)
        openQueuedFiles()
    }

    private func openQueuedFiles() {
        guard phase == .ready, client != nil, !busy, pendingAsk == nil, closeTask == nil else { return }
        let files = presentation.takeReadyFiles()
        if !files.isEmpty { open(files) }
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = openMoviePrompt
        panel.begin { response in
            if response == .OK { self.enqueue(panel.urls) }
        }
    }

    func openSubtitlePanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = AppText("Open")
        panel.begin { response in
            if response == .OK, let url = panel.url {
                self.sendStreamControl("add-subtitle", value: .string(url.path))
            }
        }
    }

    func sendStreamControl(_ action: String, value: JSONValue = .null) {
        guard let client, !busy, closeTask == nil else { return }
        playback.control(action, value: value, using: client) { [weak self] result in
            switch result {
            case .success(let response): self?.handle(response, userInitiated: false)
            case .failure(let error): self?.present(error.localizedDescription)
            }
        }
    }

    func openLanguageSettings() {
        if let languagePane = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension"),
           NSWorkspace.shared.open(languagePane) { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }

    func settingValue(_ path: String) -> JSONValue? {
        PlaybackModeSetting(rawValue: path)?.value(in: document) ?? document.value(at: path)
    }

    func edit(_ path: String, value: JSONValue) {
        if let field = descriptors.first(where: { $0.path == path }), !field.accepts(value, in: document) { return }
        do {
            var snapshot = document
            if let mode = PlaybackModeSetting(rawValue: path) {
                try mode.set(value, in: &snapshot)
            } else {
                try snapshot.set(value, at: path)
            }
            saveEdit(snapshot, path: path)
        } catch { present("This setting could not be changed.") }
    }

    func applyInterpolationPreset(_ preset: InterpolationPreset) {
        guard preset != .custom, preset != interpolationPreset else { return }
        do {
            var snapshot = document
            let exact = PlaybackModeSetting.exact.value(in: document)
            for field in presetFields {
                guard let value = preset.value(for: field.path, defaults: settingsDefaults) else {
                    throw JSONValueError.invalidPath(field.path)
                }
                try snapshot.set(value, at: field.path)
            }
            if PlaybackModeSetting.exact.value(in: snapshot) != exact {
                try PlaybackModeSetting.exact.set(exact, in: &snapshot)
            }
            saveEdit(snapshot)
        } catch { present("This setting could not be changed.") }
    }

    private func saveEdit(_ snapshot: JSONValue, path: String? = nil) {
        guard let client else { present("Playback Is Not Ready"); return }
        settings.edit(snapshot, path: path, using: client) { [weak self] message in
            self?.present(message)
        }
    }

    func flushSettings() async -> Bool {
        await settings.flush()
    }

    func prepareToClose() async -> Bool {
        if let closeTask { return await closeTask.value }
        playback.invalidateStatus()
        presentation.discardPendingFiles()
        let task = Task {
            defer { closeTask = nil }
            return await finishClosing()
        }
        closeTask = task
        return await task.value
    }

    private func finishClosing() async -> Bool {
        await openTask?.value
        await playback.waitForControl()
        while let pendingAsk {
            self.pendingAsk = nil
            showAsk = false
            if let result = await requestOpen(pendingAsk.files, action: "cancel", askID: pendingAsk.id) {
                handle(result, userInitiated: false)
            }
        }
        _ = await flushSettings()
        if streamPlayback != nil, let client {
            do {
                let request = JSONValue.object(["action": .string("stop")])
                let result = try await client.call("stream-control", request: request)
                handle(result, userInitiated: false)
            } catch {
                present(error.localizedDescription)
                return false
            }
        }
        return true
    }

    func resolveAsk(_ action: String) {
        guard let pendingAsk, !busy, closeTask == nil else { return }
        showAsk = false
        open(pendingAsk.files, action: action, askID: pendingAsk.id)
    }

    func cancelDismissedAsk() {
        if !showAsk && !showError { resolveAsk("cancel") }
    }

    private func restoreUnansweredQuestion() {
        guard pendingAsk != nil, !showError, !busy, closeTask == nil else { return }
        showAsk = true
    }

    private func open(_ files: [String], action: String = "auto", askID: String? = nil) {
        playback.invalidateStatus()
        openTask = Task {
            let result = await requestOpen(files, action: action, askID: askID)
            openTask = nil
            if let result {
                let userInitiated = closeTask == nil && action != "cancel" &&
                    !presentation.hasPendingFiles && result["stale_ask"]?.boolean != true
                handle(result, userInitiated: userInitiated, fallbackFiles: files)
            } else {
                restoreUnansweredQuestion()
            }
            openQueuedFiles()
        }
    }

    private func requestOpen(_ files: [String], action: String, askID: String?) async -> JSONValue? {
        guard let client else { return nil }
        if action != "cancel" {
            guard await flushSettings(), closeTask == nil else { return nil }
        }
        if action != "auto" { pendingAsk = nil }
        do {
            var request: [String: JSONValue] = ["action": .string(action)]
            if let askID { request["ask_id"] = .string(askID) }
            else if action != "cancel" { request["files"] = .array(files.map(JSONValue.string)) }
            return try await client.call("open", request: .object(request), timeout: 60)
        } catch let failure as PlaybackFailure {
            presentInterpolationFailure(failure)
        } catch { present(error.localizedDescription) }
        return nil
    }

    func refreshStatus() async {
        guard let client, !busy, closeTask == nil, pendingAsk == nil, !controllingStream else { return }
        let generation = playback.invalidateStatus()
        do {
            let result = try await client.call("status", timeout: 5)
            guard generation == playback.generation else { return }
            handle(result, userInitiated: false)
        } catch let failure as PlaybackFailure {
            presentInterpolationFailure(failure, updatePlayback: generation == playback.generation && !busy)
        } catch {
            if generation == playback.generation, !busy, phase == .ready { present(error.localizedDescription) }
        }
    }

    private func handle(_ result: JSONValue, userInitiated: Bool, fallbackFiles: [String] = []) {
        let status = result["status"]?.string ?? "idle"
        playback.receive(result)
        if status == "ask" {
            if playbackStatus != nil {
                _ = presentation.handle(status: "started", afterStart: "keep_open", userInitiated: false)
            }
            if !showAsk {
                let files = result["files"]?.array.compactMap(\.string) ?? fallbackFiles
                if !files.isEmpty {
                    pendingAsk = (id: result["ask_id"]?.string, files: files)
                    if closeTask == nil {
                        showMainWindow?()
                        showAsk = true
                    }
                }
            }
            return
        }
        if status == "error" {
            let message = result["message"]?.string ?? "Playback could not continue."
            if lastSessionError != message {
                lastSessionError = message
                present(message)
            }
            _ = presentation.handle(status: status, afterStart: "keep_open", userInitiated: false)
            return
        }
        lastSessionError = nil
        let after = streamPlayback != nil ? "keep_open" :
            result["after_start"]?.string ?? document.value(at: "preferences.after_start")?.string ?? "quit_app"
        let effect = presentation.handle(status: status, afterStart: after, userInitiated: userInitiated)
        if effect != .none { performEffect?(effect) }
    }

    func present(_ message: String) {
        errorMessage = AppDiagnostic(message)
        showError = true
        showMainWindow?()
    }

    private func presentInterpolationFailure(_ failure: PlaybackFailure, updatePlayback: Bool = true) {
        guard seenInterpolationFailures.insert(failure.id).inserted else { return }
        if updatePlayback {
            playback.clearStatus()
            _ = presentation.handle(status: "error", afterStart: "keep_open", userInitiated: false)
        }
        if showInterpolationFailure {
            queuedInterpolationFailures.append(failure)
            return
        }
        interpolationFailure = failure
        showInterpolationFailure = true
        showMainWindow?()
    }

    func showNextInterpolationFailure() {
        guard !showInterpolationFailure, !queuedInterpolationFailures.isEmpty else { return }
        interpolationFailure = queuedInterpolationFailures.removeFirst()
        showInterpolationFailure = true
    }
}
