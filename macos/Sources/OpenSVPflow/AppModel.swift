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
    var busy = false
    var saving = false
    var needsHomebrew = false
    var needsDependencies = false
    var setupMessage = AppText("Checking playback components…")
    var errorMessage: String?
    var showError = false
    var showInterpolationFailure = false
    private(set) var interpolationFailure: PlaybackFailure?
    var showAsk = false
    var document: JSONValue = .object([:])
    var settingsDefaults: JSONValue = .object([:])
    var descriptors: [SettingDescriptor] = []
    var limitations: [String] = []
    var settingsGroup = "Interpolation"
    var revealTargetRate = false
    private(set) var playbackStatus: PlaybackStatus?
    private(set) var streamPlayback: StreamPlayback?
    private(set) var controllingStream = false
    var presentation = PlaybackPresentation()
    var performEffect: ((PresentationEffect) -> Void)?
    var showMainWindow: (() -> Void)?
    private var client: BackendClient?
    private var pendingAsk: (id: String?, files: [String])?
    private var resolvingAsk = false
    private var statusTask: Task<Void, Never>?
    private var streamControlTask: Task<Void, Never>?
    private var saveTask: Task<Bool, Never>?
    private var revision = 0
    private var savedRevision = 0
    private var lastSessionError: String?
    private var seenInterpolationFailures: Set<String> = []
    private var queuedInterpolationFailures: [PlaybackFailure] = []
    private var statusGeneration = 0
    private var acceptedFixedFPS: JSONValue?
    let resources: URL
    let stateDirectory: URL

    init(resources: URL? = nil, stateDirectory: URL? = nil, backend: BackendClient? = nil) {
        self.resources = resources ?? Bundle.main.resourceURL ?? Bundle.main.bundleURL
        self.stateDirectory = stateDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Open SVPflow", isDirectory: true)
        client = backend
    }

    var playbackActive: Bool { presentation.playbackActive }
    var hasUnsavedChanges: Bool { savedRevision != revision }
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
        let rate = document.value(at: "playback.rate")?.string
        let streams = document.value(at: "stream.output")?.string == "hls"
        return descriptors.filter { field in
            if field.group == "Stream" { return streams || field.path == "stream.output" }
            guard field.group == "Playback" else { return false }
            if field.path == "playback.rate" { return !streams }
            if field.path == "playback.fps" { return !streams && rate == "fixed" }
            return true
        }
    }

    func prepare() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        presentation.setReady(false)
        needsHomebrew = RuntimeDiscovery.brew() == nil
        guard !needsHomebrew else {
            phase = .setup
            needsDependencies = true
            setupMessage = AppText("Install Homebrew to prepare the external playback components.")
            return
        }
        guard let python = RuntimeDiscovery.python() else {
            phase = .setup
            needsDependencies = true
            setupMessage = AppText("Install the external playback components before opening a movie.")
            return
        }
        let backend = BackendClient(python: python, resources: resources, stateDirectory: stateDirectory)
        client = backend
        do {
            let check = try await backend.call("check", timeout: 90)
            guard check["ready"]?.boolean == true else {
                phase = .setup
                needsHomebrew = check["needs_homebrew"]?.boolean ?? false
                needsDependencies = check["needs_dependencies"]?.boolean ?? true
                setupMessage = AppDiagnostic(check["message"]?.string ?? "Some playback components need attention.")
                return
            }
            let description = try await backend.call("describe")
            guard let schema = description["description"], let defaults = schema["defaults"] else {
                throw ProcessFailure.backend("The settings description is missing.")
            }
            settingsDefaults = defaults
            descriptors = try schema["fields"]?.array.map(SettingDescriptor.init) ?? []
            limitations = schema["limitations"]?.array.compactMap(\.string) ?? []
            let settings = try await backend.call("settings-get")
            guard let loaded = settings["document"] else { throw ProcessFailure.backend("The settings document is missing.") }
            document = loaded
            acceptedFixedFPS = loaded.value(at: "playback.fps")
            revision = 0
            savedRevision = 0
            phase = .ready
            presentation.setReady(true)
            await refreshStatus()
            startStatusUpdates()
            if !showAsk {
                let files = presentation.takeReadyFiles()
                if !files.isEmpty { await open(files) }
            }
        } catch {
            phase = .setup
            needsDependencies = false
            setupMessage = AppDiagnostic(error.localizedDescription)
        }
    }

    func install(_ kind: String) {
        do {
            let script = try InstallerTemplate.prepare(kind: kind, resources: resources, stateDirectory: stateDirectory)
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.open([script], withApplicationAt: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"), configuration: configuration) { _, error in
                if let error { Task { @MainActor in self.present(error.localizedDescription) } }
            }
            setupMessage = AppText("Complete the installation in Terminal, then return here to check again. Homebrew may update required related packages.")
        } catch { present(error.localizedDescription) }
    }

    func enqueue(_ urls: [URL]) {
        let files = urls.filter(\.isFileURL).map(\.path)
        guard !files.isEmpty else { return }
        presentation.enqueue(files)
        if phase == .ready && !busy && !showAsk && !resolvingAsk {
            let pending = presentation.takeReadyFiles()
            Task { await open(pending) }
        }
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
        guard let client, streamPlayback != nil, !controllingStream, !busy else { return }
        controllingStream = true
        statusGeneration &+= 1
        streamControlTask = Task {
            defer {
                controllingStream = false
                streamControlTask = nil
            }
            do {
                let result = try await client.call("stream-control", request: .object(["action": .string(action), "value": value]))
                handle(result, userInitiated: false)
            } catch { present(error.localizedDescription) }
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
        do {
            var snapshot = document
            if let mode = PlaybackModeSetting(rawValue: path) {
                try mode.set(value, in: &snapshot)
            } else {
                try snapshot.set(value, at: path)
            }
            saveEdit(snapshot, editingFixedFPS: path == "playback.fps")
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
            saveEdit(snapshot, editingFixedFPS: false)
        } catch { present("This setting could not be changed.") }
    }

    private func saveEdit(_ snapshot: JSONValue, editingFixedFPS: Bool) {
        if acceptedFixedFPS == nil { acceptedFixedFPS = document.value(at: "playback.fps") }
        document = snapshot
        revision += 1
        let previous = saveTask
        let currentRevision = revision
        let fixedFPSIsHidden = !editingFixedFPS && snapshot.value(at: "playback.rate") != .string("fixed")
        saving = true
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            _ = await previous?.value
            guard currentRevision == self.revision else { return true }
            return await self.persist(snapshot, revision: currentRevision, fixedFPSIsHidden: fixedFPSIsHidden)
        }
    }

    func flushSettings() async -> Bool {
        while let saveTask {
            let currentRevision = revision
            let saved = await saveTask.value
            if currentRevision == revision { return saved }
        }
        return true
    }

    func prepareToClose() async -> Bool {
        while let pendingAsk {
            self.pendingAsk = nil
            showAsk = false
            await open(pendingAsk.files, action: "cancel", askID: pendingAsk.id)
        }
        _ = await flushSettings()
        await streamControlTask?.value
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

    private func persist(_ snapshot: JSONValue, revision currentRevision: Int, fixedFPSIsHidden: Bool) async -> Bool {
        guard let client else { return false }
        do {
            let result: JSONValue
            do {
                result = try await client.call("settings-save", request: .object(["document": snapshot]))
            } catch ProcessFailure.backend(let message) {
                guard fixedFPSIsHidden,
                      ["Invalid target frame rate", "Target frame rate exceeds native timing fields", "Fixed FPS must be a rational string"].contains(message),
                      let acceptedFixedFPS,
                      acceptedFixedFPS != snapshot.value(at: "playback.fps") else { throw ProcessFailure.backend(message) }
                var repaired = snapshot
                try repaired.set(acceptedFixedFPS, at: "playback.fps")
                result = try await client.call("settings-save", request: .object(["document": repaired]))
            }
            let saved = result["document"]
            if let fps = saved?.value(at: "playback.fps") { acceptedFixedFPS = fps }
            if currentRevision == revision {
                if let saved { document = saved }
                savedRevision = currentRevision
                saving = false
            }
            return true
        } catch {
            if currentRevision == revision {
                saving = false
                present(error.localizedDescription)
            }
            return false
        }
    }

    func resolveAsk(_ action: String) {
        guard let pendingAsk else { return }
        self.pendingAsk = nil
        resolvingAsk = true
        showAsk = false
        Task {
            defer { resolvingAsk = false }
            await open(pendingAsk.files, action: action, askID: pendingAsk.id)
        }
    }

    func cancelDismissedAsk() {
        if !showAsk && !resolvingAsk { resolveAsk("cancel") }
    }

    private func open(_ files: [String], action: String = "auto", askID: String? = nil) async {
        guard let client, !busy else {
            if action == "auto" { presentation.enqueue(files) }
            return
        }
        guard !files.isEmpty || action == "cancel" || askID != nil else { return }
        statusGeneration &+= 1
        busy = true
        defer {
            busy = false
            if !showAsk {
                let pending = presentation.takeReadyFiles()
                if !pending.isEmpty { Task { await self.open(pending) } }
            }
        }
        if action != "cancel", !(await flushSettings()) { return }
        do {
            var request: [String: JSONValue] = ["action": .string(action)]
            if let askID { request["ask_id"] = .string(askID) }
            else if action != "cancel" { request["files"] = .array(files.map(JSONValue.string)) }
            let result = try await client.call("open", request: .object(request), timeout: 60)
            let pending = presentation.takeReadyFiles()
            presentation.enqueue(pending)
            let userInitiated = action != "cancel" && pending.isEmpty && result["stale_ask"]?.boolean != true
            handle(result, userInitiated: userInitiated, fallbackFiles: files)
        } catch let failure as PlaybackFailure {
            presentInterpolationFailure(failure)
        } catch { present(error.localizedDescription) }
    }

    func refreshStatus() async {
        guard let client, !busy, !resolvingAsk, !controllingStream else { return }
        statusGeneration &+= 1
        let generation = statusGeneration
        do {
            let result = try await client.call("status", timeout: 5)
            guard generation == statusGeneration, !busy, !resolvingAsk else { return }
            handle(result, userInitiated: false)
        } catch let failure as PlaybackFailure {
            presentInterpolationFailure(failure, updatePlayback: generation == statusGeneration && !busy)
        } catch {
            if generation == statusGeneration, !busy, phase == .ready { present(error.localizedDescription) }
        }
    }

    private func handle(_ result: JSONValue, userInitiated: Bool, fallbackFiles: [String] = []) {
        let status = result["status"]?.string ?? "idle"
        if result["output"]?.string == "hls", let playback = result["playback"] {
            streamPlayback = StreamPlayback(playback)
        } else if status != "ask" && status != "queued" {
            streamPlayback = nil
        }
        if let reported = result["playback"].flatMap(PlaybackStatus.init) {
            playbackStatus = reported
        } else if status != "ask" && status != "queued" {
            playbackStatus = nil
        }
        if status == "ask" {
            if playbackStatus != nil {
                _ = presentation.handle(status: "started", afterStart: "keep_open", userInitiated: false)
            }
            if !showAsk {
                let files = result["files"]?.array.compactMap(\.string) ?? fallbackFiles
                if !files.isEmpty {
                    pendingAsk = (id: result["ask_id"]?.string, files: files)
                    showMainWindow?()
                    showAsk = true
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

    private func startStatusUpdates() {
        statusTask?.cancel()
        statusTask = Task { [weak self] in
            while !Task.isCancelled {
                let delay = self?.streamPlayback == nil ? Duration.seconds(2) : .milliseconds(500)
                do { try await Task.sleep(for: delay) }
                catch { break }
                guard let self else { break }
                if !self.showAsk { await self.refreshStatus() }
            }
        }
    }

    func present(_ message: String) {
        errorMessage = AppDiagnostic(message)
        showError = true
        showMainWindow?()
    }

    private func presentInterpolationFailure(_ failure: PlaybackFailure, updatePlayback: Bool = true) {
        guard seenInterpolationFailures.insert(failure.id).inserted else { return }
        if updatePlayback {
            playbackStatus = nil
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
