import Foundation
import OpenSVPflowCore
import Testing
@testable import OpenSVPflow

@Test @MainActor func fileOpenRequestsApplyEachPlaybackEffectAndReopeningReattaches() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let player = root.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let script = """
    import json
    import sys
    from pathlib import Path

    if sys.argv[1] == "open":
        paths = json.load(sys.stdin)["files"]
        response = {"status": "started", "after_start": Path(paths[0]).stem,
                    "playback": {"title": Path(paths[0]).name}}
        Path(sys.argv[3], "playback.json").write_text(json.dumps(response))
    else:
        response = json.loads(Path(sys.argv[3], "playback.json").read_text())
    print(json.dumps({"ok": True, **response}))
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let backend = BackendClient(python: RuntimeDiscovery.python() ?? URL(fileURLWithPath: "/usr/bin/python3"),
                                resources: root, stateDirectory: root)
    let model = AppModel(resources: root, stateDirectory: root, backend: backend)
    model.phase = .ready
    model.presentation.setReady(true)
    var effects = [PresentationEffect]()
    model.performEffect = { [unowned model] effect in
        if effect == .terminateGUI { #expect(!model.needsClosePreparation) }
        effects.append(effect)
    }
    let modes: [(String, PresentationEffect)] = [
        ("keep_open", .keepWindow), ("menu_bar", .showMenuBar), ("quit_app", .terminateGUI)
    ]
    for (index, (mode, expected)) in modes.enumerated() {
        model.enqueue([root.appendingPathComponent(mode + ".mkv")])
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while effects.count <= index && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(effects.count == index + 1)
        #expect(effects[index] == expected)
        #expect(model.playbackStatus?.title == mode + ".mkv")
        #expect(model.presentation.menuBarActive == (mode == "menu_bar"))
    }

    let reopened = AppModel(resources: root, stateDirectory: root, backend: backend)
    reopened.performEffect = { effects.append($0) }
    await reopened.refreshStatus()
    #expect(reopened.playbackActive)
    #expect(reopened.playbackStatus?.title == "quit_app.mkv")
    #expect(effects == [.keepWindow, .showMenuBar, .terminateGUI])
}

@Test(arguments: ["hls", "mpv", "ask"])
@MainActor func closingWaitsForOpenAndStopsOnlyALateStream(response: String) async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let player = root.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let script = """
    import json
    from pathlib import Path
    import sys
    import time

    state = Path(sys.argv[3])
    request = json.load(sys.stdin)
    with (state / "actions").open("a") as log:
        log.write(request["action"] + "\\n")
    if request["action"] == "auto":
        deadline = time.monotonic() + 5
        while not (state / "release").exists() and time.monotonic() < deadline:
            time.sleep(0.01)
        if "\(response)" == "ask":
            print(json.dumps({"ok": True, "status": "ask", "ask_id": "pending", "files": request["files"]}))
        else:
            print(json.dumps({"ok": True, "status": "started", "output": "\(response)",
                              "after_start": "quit_app", "playback": {"title": "Movie"}}))
    else:
        print(json.dumps({"ok": True, "status": "idle"}))
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let backend = BackendClient(python: RuntimeDiscovery.python() ?? URL(fileURLWithPath: "/usr/bin/python3"),
                                resources: root, stateDirectory: root)
    let model = AppModel(backend: backend)
    model.phase = .ready
    model.presentation.setReady(true)
    var effects = [PresentationEffect]()
    model.performEffect = { effects.append($0) }
    let actions = root.appendingPathComponent("actions")
    model.enqueue([root.appendingPathComponent("movie.mkv")])
    #expect(model.needsClosePreparation)
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while !FileManager.default.fileExists(atPath: actions.path) && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
    }
    try #require(FileManager.default.fileExists(atPath: actions.path))
    model.enqueue([root.appendingPathComponent("another.mkv")])
    let concurrentClose = Task { await model.prepareToClose() }
    let release = Task { try Data().write(to: root.appendingPathComponent("release")) }
    #expect(await model.prepareToClose())
    #expect(await concurrentClose.value)
    try await release.value
    #expect(!model.busy)
    #expect(!model.needsClosePreparation)
    #expect(model.streamPlayback == nil)
    #expect(effects.isEmpty)
    let expected = ["hls": "auto\nstop\n", "mpv": "auto\n", "ask": "auto\ncancel\n"]
    #expect(try String(contentsOf: actions, encoding: .utf8) == expected[response])
    #expect(!model.presentation.hasPendingFiles)
}

@Test @MainActor func closingBeforeOpenIsDispatchedSkipsPlayback() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["new"])
    model.presentation.setReady(true)
    model.enqueue([fixture.state.appendingPathComponent("movie.mkv")])
    #expect(model.needsClosePreparation)
    #expect(await model.prepareToClose())
    #expect(!model.needsClosePreparation)
    #expect(try String(contentsOf: answers, encoding: .utf8).isEmpty)
}

@Test @MainActor func closingWhileAQueueAnswerWaitsForSettingsCancelsTheQuestion() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["first"])
    await model.refreshStatus()
    try #require(model.showAsk)
    model.edit("playback.fps", value: .string(""))
    model.resolveAsk("append")
    #expect(await model.prepareToClose())
    #expect(try String(contentsOf: answers, encoding: .utf8) == "cancel:first\n")
}

@Test(arguments: ["close", "retry"])
@MainActor func rejectedSaveKeepsTheUnansweredQuestionForCloseOrRetry(next: String) async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["first"])
    await model.refreshStatus()
    try #require(model.showAsk)
    model.edit("playback.fps", value: .string(""))
    model.resolveAsk("append")
    try await waitForOpenToFinish(model)
    try #require(model.showError)
    #expect(try String(contentsOf: answers, encoding: .utf8).isEmpty)

    if next == "retry" {
        model.showError = false
        try #require(model.showAsk)
        model.edit("playback.fps", value: .string("120"))
        model.resolveAsk("append")
        try await waitForOpenToFinish(model)
        #expect(!model.showAsk)
    }

    #expect(await model.prepareToClose())
    let expected = next == "close" ? "cancel:first\n" : "append:first\n"
    #expect(try String(contentsOf: answers, encoding: .utf8) == expected)
}

@MainActor private func waitForOpenToFinish(_ model: AppModel) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while model.busy && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
    }
    try #require(!model.busy)
}

@Test @MainActor func rejectedAutosaveDoesNotVetoQuitAndPreservesAcceptedSettings() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    fixture.model.edit("playback.fps", value: .string("144"))
    #expect(await fixture.model.flushSettings())
    fixture.model.edit("playback.fps", value: .string(""))
    #expect(await fixture.model.flushSettings() == false)
    #expect(fixture.model.hasUnsavedChanges)
    #expect(await fixture.model.prepareToClose())
    let saved = try await fixture.client.call("settings-get")
    #expect(saved["document"]?.value(at: "playback.fps") == .string("144"))
}

@Test @MainActor func windowCloseWaitsForRejectedPendingSaveWithoutVetoingExit() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let original = fixture.model.document
    fixture.model.edit("playback.fps", value: .string(""))
    #expect(await fixture.model.prepareToClose())
    #expect(fixture.model.showError)
    let saved = try await fixture.client.call("settings-get")
    #expect(saved["document"] == original)
}

@Test @MainActor func rapidEditsOnlyDelayOneAutosave() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = try fixture.recordingSaves()
    for fps in 61...68 {
        model.edit("playback.fps", value: .string(String(fps)))
    }
    #expect(await model.flushSettings())
    #expect(try fixture.savedPlaybackRates() == ["68"])
    #expect(model.document.value(at: "playback.fps") == .string("68"))
    #expect(!model.saving)
    #expect(!model.hasUnsavedChanges)
}

@Test @MainActor func unrelatedEditPreservesNativeIntegerFlags() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let settings = fixture.state.appendingPathComponent("settings.json")
    let source = Data(#"{"schema":2,"interpolation":{"native":{"smooth":{"debug":{"flags":9223372036854775807}}}}}"#.utf8)
    try source.write(to: settings)
    fixture.model.document = try #require(try await fixture.client.call("settings-get")["document"])
    fixture.model.edit("preferences.after_start", value: .string("keep_open"))
    try #require(await fixture.model.flushSettings())
    let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as? [String: Any]
    let interpolation = saved?["interpolation"] as? [String: Any]
    let native = interpolation?["native"] as? [String: Any]
    let smooth = native?["smooth"] as? [String: Any]
    let debug = smooth?["debug"] as? [String: Int64]
    #expect(debug?["flags"] == Int64.max)
}

@Test @MainActor func cancelReachesPlayerAfterARejectedSave() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["first"])
    model.edit("playback.fps", value: .string(""))
    try #require(await model.flushSettings() == false)
    await model.refreshStatus()
    try #require(model.showAsk)
    #expect(await model.prepareToClose())
    let answer = try #require(try? String(contentsOf: answers, encoding: .utf8))
    #expect(answer == "cancel:first\n")
    await model.refreshStatus()
    #expect(!model.showAsk)
}

@Test @MainActor func resolvingOneQuestionPresentsTheNextWithItsOwnID() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["first", "second"])
    await model.refreshStatus()
    try #require(model.showAsk)
    model.resolveAsk("append")
    for _ in 0..<100 where !model.showAsk {
        try await Task.sleep(for: .milliseconds(20))
    }
    try #require(model.showAsk)
    model.cancelDismissedAsk()
    #expect(model.showAsk)
    #expect(await model.prepareToClose())
    let answer = try #require(try? String(contentsOf: answers, encoding: .utf8))
    #expect(answer == "append:first\ncancel:second\n")
}

@Test @MainActor func closingCancelsAllQueuedPlaybackQuestions() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let (model, answers) = try makeAskBackend(fixture, ids: ["first", "second"])
    await model.refreshStatus()
    try #require(model.showAsk)
    #expect(await model.prepareToClose())
    let answer = try #require(try? String(contentsOf: answers, encoding: .utf8))
    #expect(answer == "cancel:first\ncancel:second\n")
    #expect(!model.showAsk)
}

@MainActor private func makeAskBackend(_ fixture: SettingsFixture, ids: [String]) throws -> (AppModel, URL) {
    let player = fixture.state.appendingPathComponent("ask-fixture/player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    let answers = fixture.state.appendingPathComponent("answers")
    try Data().write(to: answers)
    try JSONEncoder().encode(ids).write(to: fixture.state.appendingPathComponent("questions.json"))
    let script = """
    import json
    from pathlib import Path
    import sys

    command = sys.argv[1]
    state = Path(sys.argv[3])
    questions = json.loads((state / "questions.json").read_text())
    answers = state / "answers"
    pending = questions[len(answers.read_text().splitlines()):]
    request = json.load(sys.stdin)
    if command == "settings-save":
        document = request["document"]
        if document["playback"]["fps"]:
            response = {"ok": True, "document": document}
        else:
            response = {"ok": False, "message": "Invalid target frame rate"}
    else:
        if command == "open" and pending and request.get("ask_id") == pending[0]:
            with answers.open("a") as stream:
                stream.write(request["action"] + ":" + pending.pop(0) + "\\n")
        response = {"ok": True, "status": "idle"}
        if pending:
            response = {"ok": True, "status": "ask", "ask_id": pending[0],
                        "files": ["/fixture/" + pending[0] + ".mkv"]}
    print(json.dumps(response))
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let resources = player.deletingLastPathComponent()
    let backend = BackendClient(python: fixture.client.python, resources: resources, stateDirectory: fixture.state)
    let model = AppModel(resources: resources, stateDirectory: fixture.state, backend: backend)
    model.document = .object(["playback": .object(["rate": .string("fixed"), "fps": .string("60")])])
    model.phase = .ready
    return (model, answers)
}

@Test @MainActor func closingPersistsValidPendingChangesBeforeExit() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    fixture.model.edit("preferences.after_start", value: .string("keep_open"))
    #expect(await fixture.model.prepareToClose())
    #expect(fixture.model.hasUnsavedChanges == false)
    let saved = try await fixture.client.call("settings-get")
    #expect(saved["document"]?.value(at: "preferences.after_start") == .string("keep_open"))
}

@Test @MainActor func leavingFixedRateKeepsLastAcceptedFPSWhenTheDraftIsInvalid() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    fixture.model.edit("playback.rate", value: .string("fixed"))
    fixture.model.edit("playback.fps", value: .string("144"))
    #expect(await fixture.model.flushSettings())
    fixture.model.edit("playback.fps", value: .string(""))
    fixture.model.edit("playback.rate", value: .string("monitor_half"))
    #expect(await fixture.model.flushSettings())
    let saved = try await fixture.client.call("settings-get")
    #expect(saved["document"]?.value(at: "playback.rate") == .string("monitor_half"))
    #expect(saved["document"]?.value(at: "playback.fps") == .string("144"))
}

@Test @MainActor func changingOutputsRestoresOnlyRejectedHiddenRates() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    model.edit("playback.rate", value: .string("fixed"))
    model.edit("playback.fps", value: .string("144"))
    try #require(await model.flushSettings())

    model.edit("playback.fps", value: .string(""))
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.fps", value: .string("29.97"))
    try #require(await model.flushSettings())
    #expect(model.document.value(at: "playback.rate") == .string("fixed"))
    #expect(model.document.value(at: "playback.fps") == .string("144"))
    #expect(model.document.value(at: "stream.fps") == .string("30000/1001"))

    model.edit("stream.fps", value: .string("61"))
    model.edit("stream.output", value: .string("mpv"))
    model.edit("playback.fps", value: .string("120"))
    try #require(await model.flushSettings())
    let saved = try #require(try await fixture.client.call("settings-get")["document"])
    #expect(saved.value(at: "stream.output") == .string("mpv"))
    #expect(saved.value(at: "stream.fps") == .string("30000/1001"))
    #expect(saved.value(at: "playback.fps") == .string("120"))
    #expect(!model.showError)
}

@Test(arguments: [("host:9090", "kodi.local"), ("other.local", "other.local")])
@MainActor func localPlaybackRestoresOnlyARejectedHiddenKodiAddress(draft: String, expected: String) async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = try makeOpeningModel(fixture)
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.kodi_host", value: .string("kodi.local"))
    try #require(await model.flushSettings())

    model.edit("stream.kodi_host", value: .string(draft))
    model.edit("stream.fps", value: .string("30"))
    model.edit("stream.output", value: .string("mpv"))
    model.enqueue([fixture.state.appendingPathComponent("clip.mkv")])
    try await waitForOpenToFinish(model)
    #expect(!model.showError)
    let record = fixture.state.appendingPathComponent("opened-with.json")
    let data = try #require(try? Data(contentsOf: record))
    let saved = try JSONValue.parse(data)
    #expect(saved.value(at: "stream.output") == .string("mpv"))
    #expect(saved.value(at: "stream.kodi_host") == .string(expected))
    #expect(saved.value(at: "stream.fps") == .string("30"))
}

@Test @MainActor func aVisibleInvalidKodiAddressRemainsEditableAndBlocksSaving() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.kodi_host", value: .string("host:9090"))
    model.edit("stream.fps", value: .string("30"))
    #expect(await model.flushSettings() == false)
    #expect(model.document.value(at: "stream.kodi_host") == .string("host:9090"))
    #expect(model.hasUnsavedChanges)
    #expect(model.showError)
}

@Test @MainActor func switchingToMonitorCanRecoverBothHiddenDraftsInOneSave() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    model.edit("playback.rate", value: .string("fixed"))
    model.edit("playback.fps", value: .string("-1"))
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.fps", value: .string("9"))
    model.edit("stream.output", value: .string("mpv"))
    model.edit("playback.rate", value: .string("monitor_half"))
    try #require(await model.flushSettings())
    #expect(model.document.value(at: "playback.rate") == .string("monitor_half"))
    #expect(model.document.value(at: "playback.fps") == .string("120"))
    #expect(model.document.value(at: "stream.fps") == .string("60000/1001"))
}

@Test @MainActor func hiddenValidRateIsSavedAndVisibleInvalidRateStillBlocksOpening() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.fps", value: .string("30"))
    model.edit("stream.output", value: .string("mpv"))
    try #require(await model.flushSettings())
    #expect(model.document.value(at: "stream.fps") == .string("30"))
    model.edit("stream.output", value: .string("hls"))
    model.edit("stream.fps", value: .string(""))
    model.edit("preferences.after_start", value: .string("menu_bar"))
    #expect(await model.flushSettings() == false)
    #expect(model.document.value(at: "stream.fps") == .string(""))
    #expect(model.hasUnsavedChanges)
    #expect(model.showError)
}

@Test @MainActor func messageAloneDoesNotIdentifyAnInvalidSetting() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = try fixture.recordingSaves(failure: .object([
        "ok": .bool(false), "message": .string("Invalid target frame rate")
    ]))
    model.edit("playback.fps", value: .string("150"))
    model.edit("playback.rate", value: .string("monitor_half"))
    #expect(await model.flushSettings() == false)
    #expect(try fixture.savedPlaybackRates() == ["150"])
    #expect(model.showError)
}

@Test @MainActor func rejectedFallbackRateIsRetriedOnlyOnceRegardlessOfMessage() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = try fixture.recordingSaves(failure: .object([
        "ok": .bool(false), "field": .string("playback.fps"), "message": .string("Rejected by backend")
    ]))
    model.edit("playback.fps", value: .string("0"))
    model.edit("stream.output", value: .string("hls"))
    #expect(await model.flushSettings() == false)
    #expect(try fixture.savedPlaybackRates() == ["0", "120"])
    #expect(model.showError)
}

@Test @MainActor func numericSettingsAcceptOnlyInRangeValuesOnTheDeclaredStep() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    try await fixture.loadSchema()
    for width: Double in [1, 19, 63, 65, 1920.5, 3842] {
        model.edit("stream.width", value: .number(width))
        #expect(model.settingValue("stream.width") == .number(1920))
    }
    model.edit("interpolation.mask_area_blend", value: .number(0.35))
    #expect(model.settingValue("interpolation.mask_area_blend") == .number(0.4))
    #expect(!model.hasUnsavedChanges)
    for width: Double in [64, 3840, 1922] {
        model.edit("stream.width", value: .number(width))
        #expect(model.settingValue("stream.width") == .number(width))
    }
    model.edit("interpolation.mask_area_blend", value: .number(0.3))
    try #require(await model.flushSettings())
    #expect(model.settingValue("interpolation.mask_area_blend") == .number(0.3))
    #expect(!model.showError)
}

@Test @MainActor func legacySearchRadiusIsOnlySelectableWithPreservedSettings() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    try await fixture.loadSchema()
    let path = "interpolation.mv_radius"
    let radius = try #require(model.descriptors.first { $0.path == path })
    #expect(radius.options(in: model.document).map(\.value) == [.number(0), .number(1), .number(2), .number(3)])
    model.edit(path, value: .string("legacy"))
    #expect(model.settingValue(path) == .number(2))
    #expect(!model.hasUnsavedChanges)

    let legacy: JSONValue = .object(["backend": .string("cpu")])
    model.document = try #require(try await fixture.client.call("settings-save", request: .object(["document": legacy]))["document"])
    #expect(radius.options(in: model.document).contains { $0.value == .string("legacy") })
    model.edit(path, value: .number(1))
    try #require(await model.flushSettings())
    model.edit(path, value: .string("legacy"))
    try #require(await model.flushSettings())
    #expect(model.settingValue(path) == .string("legacy"))
    #expect(model.document.value(at: "legacy.settings.backend") == .string("cpu"))
}

@Test @MainActor func interpolationPresetsPersistOnlyTheirTabValues() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    try await fixture.loadSchema()
    #expect(fixture.model.interpolationPreset == .factory)
    fixture.model.edit("interpolation.gpu_queues", value: .number(3))
    fixture.model.edit("preferences.after_start", value: .string("keep_open"))
    #expect(fixture.model.interpolationPreset == .factory)
    fixture.model.edit("playback.rate", value: .string("fixed"))
    fixture.model.edit("playback.fps", value: .string("144"))
    #expect(fixture.model.interpolationPreset == .factory)
    fixture.model.applyInterpolationPreset(.smooth)
    #expect(fixture.model.interpolationPreset == .smooth)
    #expect(await fixture.model.flushSettings())
    let saved = try #require(try await fixture.client.call("settings-get")["document"])
    #expect(saved.value(at: "interpolation.fi_mode") == .number(5))
    #expect(saved.value(at: "interpolation.fi_precision") == .number(4))
    #expect(saved.value(at: "interpolation.mv_grid") == .number(16))
    #expect(saved.value(at: "interpolation.output_bits") == .number(8))
    #expect(saved.value(at: "playback.rate") == .string("fixed"))
    #expect(saved.value(at: "playback.fps") == .string("144"))
    #expect(saved.value(at: "interpolation.gpu_queues") == .number(3))
    #expect(saved.value(at: "preferences.after_start") == .string("keep_open"))
    fixture.model.document = saved
    #expect(fixture.model.interpolationPreset == .smooth)
    fixture.model.edit("playback.fps", value: .string("150"))
    #expect(fixture.model.interpolationPreset == .smooth)
    fixture.model.edit("interpolation.fi_precision", value: .number(2))
    #expect(fixture.model.interpolationPreset == .custom)
    fixture.model.edit("interpolation.fi_precision", value: .number(4))
    #expect(fixture.model.interpolationPreset == .smooth)
    fixture.model.applyInterpolationPreset(.factory)
    #expect(fixture.model.interpolationPreset == .factory)
    #expect(fixture.model.document.value(at: "playback.rate") == .string("fixed"))
    #expect(fixture.model.document.value(at: "playback.fps") == .string("150"))
    #expect(await fixture.model.flushSettings())
}

@Test @MainActor func exactAndFastLevelPersistIndependentlyOfPresets() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    try await fixture.loadSchema()

    #expect(fixture.model.playbackFields.map(\.path) == ["stream.output", "playback.rate", "playback.exact", "playback.fast_level"])
    #expect(fixture.model.settingValue("playback.exact") == .bool(true))
    #expect(fixture.model.settingValue("playback.fast_level") == .number(0))
    fixture.model.edit("playback.exact", value: .bool(false))
    fixture.model.edit("playback.fast_level", value: .number(0))
    #expect(fixture.model.interpolationPreset == .factory)
    fixture.model.applyInterpolationPreset(.smooth)
    #expect(fixture.model.interpolationPreset == .smooth)
    #expect(await fixture.model.flushSettings())
    let saved = try #require(try await fixture.client.call("settings-get")["document"])
    #expect(saved.value(at: "playback.exact") == nil)
    #expect(saved.value(at: "interpolation.native.analyse.exact") == .bool(false))
    #expect(saved.value(at: "interpolation.native.smooth.fast") == .number(0))

    fixture.model.edit("playback.fast_level", value: .number(3))
    fixture.model.edit("playback.exact", value: .bool(true))
    fixture.model.applyInterpolationPreset(.factory)
    #expect(await fixture.model.flushSettings())
    let updated = try #require(try await fixture.client.call("settings-get")["document"])
    #expect(updated.value(at: "interpolation.native.analyse.exact") == .bool(true))
    for stage in ["super", "analyse", "smooth"] {
        #expect(updated.value(at: "interpolation.native.\(stage).fast") == .number(3))
    }
}

@Test @MainActor func choosingFastLevelKeepsLegacyExactAndUnrelatedOverrides() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let legacy: JSONValue = .object([
        "native": .object([
            "super": .object(["fast": .number(1)]),
            "analyse": .object(["fast": .number(2)]),
            "smooth": .object(["fast": .number(3), "mask": .object(["cover": .number(17)])])
        ])
    ])
    fixture.model.document = try #require(try await fixture.client.call("settings-save", request: .object(["document": legacy]))["document"])
    #expect(fixture.model.settingValue("playback.exact") == .bool(false))
    #expect(fixture.model.settingValue("playback.fast_level") == .string("custom"))
    fixture.model.edit("playback.fast_level", value: .number(1))
    #expect(await fixture.model.flushSettings())
    #expect(fixture.model.settingValue("playback.exact") == .bool(false))
    #expect(fixture.model.settingValue("playback.fast_level") == .number(1))
    let saved = try #require(try await fixture.client.call("settings-get")["document"])
    #expect(saved.value(at: "legacy.settings.native.smooth.mask.cover") == .number(17))
    #expect(saved.value(at: "interpolation.native.analyse.exact") == nil)
    for stage in ["super", "analyse", "smooth"] {
        #expect(saved.value(at: "interpolation.native.\(stage).fast") == .number(1))
    }
}

@Test @MainActor func presetPreservesImplicitExactOnAMigratedCPUProfile() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let legacy: JSONValue = .object(["backend": .string("cpu")])
    fixture.model.document = try #require(try await fixture.client.call("settings-save", request: .object(["document": legacy]))["document"])
    try await fixture.loadSchema()
    #expect(fixture.model.settingValue("playback.exact") == .bool(true))

    fixture.model.applyInterpolationPreset(.smooth)
    #expect(await fixture.model.flushSettings())
    #expect(fixture.model.document.value(at: "interpolation.backend") == .string("gpu"))
    #expect(fixture.model.settingValue("playback.exact") == .bool(true))
}

@MainActor private func makeOpeningModel(_ fixture: SettingsFixture) throws -> AppModel {
    try FileManager.default.createDirectory(at: fixture.state, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let resources = fixture.state.appendingPathComponent("prototype")
    let player = resources.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    let source = fixture.client.resources.appendingPathComponent("player/application.py").path
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    let sourceLiteral = String(decoding: try encoder.encode(source), as: UTF8.self)
    let script = """
    import json
    from pathlib import Path
    import runpy
    import sys

    source = \(sourceLiteral)
    if sys.argv[1] == "open":
        state = Path(sys.argv[sys.argv.index("--state-dir") + 1])
        (state / "opened-with.json").write_bytes((state / "settings.json").read_bytes())
        print(json.dumps({"ok": True, "status": "idle"}))
    else:
        sys.path.insert(0, str(Path(source).parent))
        runpy.run_path(source, run_name="__main__")
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let client = BackendClient(python: fixture.client.python, resources: resources, stateDirectory: fixture.state)
    let model = AppModel(backend: client)
    model.document = fixture.model.document
    model.phase = .ready
    model.presentation.setReady(true)
    return model
}

@Test @MainActor func openingAFileWaitsForPendingPlaybackModeEdits() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = try makeOpeningModel(fixture)
    model.edit("playback.exact", value: .bool(false))
    model.edit("playback.fast_level", value: .number(2))
    model.enqueue([fixture.state.appendingPathComponent("clip.mkv")])
    let record = fixture.state.appendingPathComponent("opened-with.json")
    for _ in 0..<100 where !FileManager.default.fileExists(atPath: record.path) {
        try await Task.sleep(for: .milliseconds(20))
    }
    let data = try #require(try? Data(contentsOf: record), "Opening failed: \(model.errorMessage ?? "missing record")")
    let saved = try JSONValue.parse(data)
    #expect(saved.value(at: "interpolation.native.analyse.exact") == .bool(false))
    #expect(saved.value(at: "interpolation.native.smooth.fast") == .number(2))
}

@Test @MainActor func playbackFailureSurfacesItsReasonOnce() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let failure = fixture.state.appendingPathComponent("event.json")
    let event: JSONValue = .object([
        "ok": .bool(false),
        "status": .string("error"),
        "failure_id": .string("attempt-1"),
        "file_title": .string("Movie.mkv"),
        "message": .string("Display refresh rate is unavailable."),
        "rate_error": .bool(true)
    ])
    try event.encoded().write(to: failure)
    await fixture.model.refreshStatus()
    #expect(fixture.model.showInterpolationFailure)
    #expect(fixture.model.interpolationFailure?.title == "Movie.mkv")
    #expect(fixture.model.interpolationFailure?.message == "Display refresh rate is unavailable.")
    #expect(fixture.model.interpolationFailure?.rateError == true)

    fixture.model.showInterpolationFailure = false
    try event.encoded().write(to: failure)
    await fixture.model.refreshStatus()
    #expect(!fixture.model.showInterpolationFailure)
    #expect(!fixture.model.showError)
}

@Test @MainActor func overlappingStatusChecksStillShowTheConsumedFailure() async throws {
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let resources = fixture.state.appendingPathComponent("fixture")
    let player = resources.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    let script = """
    import json
    from pathlib import Path
    import sys
    import time
    first = Path(sys.argv[3]) / "first"
    second = first.with_name("second")
    if first.exists():
        second.touch()
        print(json.dumps({"ok": True, "status": "idle"}))
    else:
        first.touch()
        deadline = time.monotonic() + 3
        while not second.exists() and time.monotonic() < deadline:
            time.sleep(0.01)
        print(json.dumps({"ok": False, "status": "error", "failure_id": "consumed",
                          "message": "Display refresh rate is unavailable."}))
        sys.exit(1)
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let client = BackendClient(python: fixture.client.python, resources: resources, stateDirectory: fixture.state)
    let model = AppModel(backend: client)
    let polling = Task { await model.refreshStatus() }
    for _ in 0..<100 where !FileManager.default.fileExists(atPath: fixture.state.appendingPathComponent("first").path) {
        try await Task.sleep(for: .milliseconds(20))
    }
    await model.refreshStatus()
    await polling.value
    #expect(model.interpolationFailure?.id == "consumed")
    #expect(model.showInterpolationFailure)
}

@MainActor struct SettingsFixture {
    let client: BackendClient
    let model: AppModel
    let state: URL

    init() async throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        state = FileManager.default.temporaryDirectory.appendingPathComponent("open-svpflow-lifecycle-" + UUID().uuidString)
        client = BackendClient(python: RuntimeDiscovery.python() ?? URL(fileURLWithPath: "/usr/bin/python3"), resources: root, stateDirectory: state)
        let loaded = try await client.call("settings-get")
        model = AppModel(resources: root, stateDirectory: state, backend: client)
        model.document = try #require(loaded["document"])
    }

    func loadSchema() async throws {
        let schema = try #require(try await client.call("describe")["description"])
        model.settingsDefaults = try #require(schema["defaults"])
        model.descriptors = try schema["fields"]?.array.map(SettingDescriptor.init) ?? []
    }

    func recordingSaves(failure: JSONValue? = nil) throws -> AppModel {
        let player = state.appendingPathComponent("recording/player")
        try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
        try failure?.encoded().write(to: state.appendingPathComponent("failure.json"))
        let script = """
        import json
        from pathlib import Path
        import sys

        assert sys.argv[1] == "settings-save"
        document = json.load(sys.stdin)["document"]
        state = Path(sys.argv[3])
        with (state / "saves").open("a") as log:
            log.write(document["playback"]["fps"] + "\\n")
        failure = state / "failure.json"
        print(failure.read_text() if failure.exists() else json.dumps({"ok": True, "document": document}))
        """
        try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
        let backend = BackendClient(python: client.python, resources: player.deletingLastPathComponent(), stateDirectory: state)
        let recording = AppModel(backend: backend)
        recording.document = model.document
        return recording
    }

    func savedPlaybackRates() throws -> [String] {
        let log = try String(contentsOf: state.appendingPathComponent("saves"), encoding: .utf8)
        return log.components(separatedBy: .newlines).filter { !$0.isEmpty }
    }

    func remove() {
        try? FileManager.default.removeItem(at: state)
    }
}

@Test @MainActor func playbackCoordinatorKeepsQueuedMetadataAndClearsItOnIdle() {
    let playback = PlaybackCoordinator()
    playback.receive(.object(["status": .string("started"), "output": .string("hls"),
                              "playback": .object(["title": .string("A film")])]))
    playback.receive(.object(["status": .string("queued")]))
    #expect(playback.stream?.title == "A film")
    #expect(playback.status?.title == "A film")
    playback.receive(.object(["status": .string("idle")]))
    #expect(playback.stream == nil)
    #expect(playback.status == nil)
}

@Test @MainActor func preparationStopsBeforeSettingsWhenTheRuntimeIsUnavailable() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let player = root.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let script = """
    import json, sys
    assert sys.argv[1] == "check"
    print(json.dumps({"ok": True, "ready": False, "needs_dependencies": True, "message": "Offline"}))
    """
    try Data(script.utf8).write(to: player.appendingPathComponent("application.py"))
    let client = BackendClient(python: URL(fileURLWithPath: "/usr/bin/python3"), resources: root, stateDirectory: root)
    let setup = try await PlaybackSetup.load(using: client)
    guard case .unavailable(let issue) = setup else {
        Issue.record("An unavailable runtime cannot start playback")
        return
    }
    #expect(issue.message == "Offline")
    #expect(issue.needsDependencies)
    #expect(!issue.needsHomebrew)
}
