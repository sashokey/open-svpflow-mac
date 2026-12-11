import AppKit
import SwiftUI
import OpenSVPflowCore
import Testing
@testable import OpenSVPflow

@Test(arguments: [(0.35, 0.4), (0.35, 0.3), (0.95, 1.0), (0.05, 0.0), (0.3, 0.4), (0.3, 0.2)])
@MainActor func stepperMovesAnImportedValueToTheAdjacentValidPoint(initial: Double, expected: Double) async throws {
    _ = NSApplication.shared
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    let model = fixture.model
    try await fixture.loadSchema()
    let path = "interpolation.mask_area_blend"
    let field = try #require(model.descriptors.first { $0.path == path })
    var imported = model.document
    try imported.set(.number(initial), at: path)
    let result = try await fixture.client.call("settings-save", request: .object(["document": imported]))
    model.document = try #require(result["document"])
    let host = NSHostingView(rootView: SettingRow(field: field, model: model))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 100),
                          styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    #expect(!window.isVisible)
    #expect(model.settingValue(path) == .number(initial))
    #expect(!model.hasUnsavedChanges)

    let control = try #require(stepper(in: host))
    control.doubleValue += expected > initial ? control.increment : -control.increment
    try #require(control.sendAction(control.action, to: control.target))
    #expect(model.settingValue(path)?.number == expected)
    try #require(await model.flushSettings())
    let saved = try await fixture.client.call("settings-get")
    #expect(saved["document"]?.value(at: path) == .number(expected))
}

@MainActor private func stepper(in view: NSView) -> NSStepper? {
    if let control = view as? NSStepper { return control }
    for subview in view.subviews {
        if let control = stepper(in: subview) { return control }
    }
    return nil
}

@Test func numericInputKeepsIntermediateTextOutOfSettingsAndUsesLocalDecimals() throws {
    let width = try SettingDescriptor(.object([
        "path": .string("stream.width"), "label": .string("Width"), "kind": .string("integer"),
        "min": .number(64), "max": .number(3840), "step": .number(2)
    ]))
    let input = SettingNumberFormat(width).locale(Locale(identifier: "en_US"))
    for draft in ["", "1", "19", "1919", "3842", "64.5"] {
        #expect(throws: (any Error).self) { try input.parseStrategy.parse(draft) }
    }
    #expect(try input.parseStrategy.parse("1920") == 1920)

    let blend = try SettingDescriptor(.object([
        "path": .string("interpolation.mask_area_blend"), "label": .string("Blend"), "kind": .string("number"),
        "min": .number(0), "max": .number(1), "step": .number(0.1)
    ]))
    let format = SettingNumberFormat(blend).locale(Locale(identifier: "ru_RU"))
    #expect(throws: (any Error).self) { try format.parseStrategy.parse("0,35") }
    #expect(try format.parseStrategy.parse("0,3") == 0.3)
    #expect(format.format(0.3) == "0,3")
    for text in ["0,1", "0,3", "0,7", "0,9"] {
        let value = try format.parseStrategy.parse(text)
        let json = JSONValue.number(NSDecimalNumber(decimal: value).doubleValue)
        #expect(blend.accepts(json, in: .object([:])))
    }
}

@Test @MainActor func fixedFrameRateIsEditableOnlyWhenFixedIsSelected() throws {
    let model = AppModel()
    model.descriptors = try ["playback.rate", "playback.fps"].map { path in
        try SettingDescriptor(.object([
            "path": .string(path),
            "label": .string(path),
            "kind": .string("text"),
            "group": .string("Playback")
        ]))
    }
    for (rate, paths) in [
        ("monitor", ["playback.rate"]),
        ("source_2", ["playback.rate"]),
        ("fixed", ["playback.rate", "playback.fps"]),
        ("monitor_half", ["playback.rate"])
    ] {
        try model.document.set(.string(rate), at: "playback.rate")
        #expect(model.playbackFields.map(\.path) == paths)
    }
}

@Test func partialPlaybackStatusDoesNotInventMetricsOrInterpolation() throws {
    let status = try #require(PlaybackStatus(.object([
        "title": .string("Example Movie.mkv"),
        "paused": .bool(true),
        "interpolation": .null,
        "target_fps": .null,
        "quality": .string("future-status"),
        "output_drops": .null,
        "decoder_drops": .number(-1),
        "display_delays": .number(1.5),
        "av_offset_ms": .null
    ])))
    #expect(status.title == "Example Movie.mkv")
    #expect(status.paused)
    #expect(status.interpolation == nil)
    #expect(status.targetFPS == nil)
    #expect(status.quality == .checking)
    #expect(status.outputDrops == nil)
    #expect(status.decoderDrops == nil)
    #expect(status.displayDelays == nil)
    #expect(status.avOffsetMilliseconds == nil)
}

@Test @MainActor func streamModeShowsItsRateAndBitrateInsteadOfMonitorRate() throws {
    let model = AppModel()
    model.descriptors = try [("stream.output", "Stream"), ("stream.fps", "Stream"), ("stream.video_mbps", "Stream"),
                             ("playback.rate", "Playback"), ("playback.fps", "Playback"), ("playback.exact", "Playback")].map { path, group in
        try SettingDescriptor(.object(["path": .string(path), "label": .string(path), "kind": .string("text"), "group": .string(group)]))
    }
    try model.document.set(.string("hls"), at: "stream.output")
    #expect(model.playbackFields.map(\.path) == ["stream.output", "stream.fps", "stream.video_mbps", "playback.exact"])
    try model.document.set(.string("mpv"), at: "stream.output")
    #expect(model.playbackFields.map(\.path) == ["stream.output", "playback.rate", "playback.exact"])
}


@Test @MainActor func mainWindowCannotBeResizedOrZoomed() throws {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 420),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.title = "Open SVPflow"
    defer { window.close() }
    let delegate = ApplicationDelegate()
    delegate.connectWindow()
    #expect(window.delegate === delegate)
    #expect(!window.styleMask.contains(.resizable))
    #expect(window.standardWindowButton(.zoomButton)?.isEnabled != true)
    #expect(window.collectionBehavior.contains(.fullScreenNone))
}

@Test @MainActor func mainWindowFitsTheEntireKodiProfile() async throws {
    _ = NSApplication.shared
    let source = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let state = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: state) }
    let backend = BackendClient(python: RuntimeDiscovery.python() ?? URL(fileURLWithPath: "/usr/bin/python3"),
                                resources: source, stateDirectory: state)
    let result = try await backend.call("describe")
    let schema = try #require(result["description"])
    let model = AppModel(backend: backend)
    model.phase = .ready
    model.document = try #require(schema["defaults"])
    model.descriptors = try schema["fields"]?.array.map(SettingDescriptor.init) ?? []
    let local = NSHostingView(rootView: MainView(model: model)).fittingSize
    try model.document.set(.string("hls"), at: "stream.output")
    let displayMatch = try #require(model.playbackFields.first { $0.path == "stream.match_kodi_display" })
    #expect(displayMatch.label == "Match Kodi display")
    #expect(displayMatch.kind == "boolean")
    #expect(model.settingValue(displayMatch.path) == .bool(false))
    let root = NSHostingView(rootView: MainView(model: model))
    let streaming = root.fittingSize
    #expect(local.width == 540)
    #expect(streaming.width == local.width)
    #expect(streaming.height > 420)
    #expect(streaming.height > local.height + 80)
    #expect(streaming.height <= 680)
}

@Test func streamPlaybackDistinguishesKodiDisplayMatchingStates() {
    let manual = StreamPlayback(.object([:]))
    let unavailable = StreamPlayback(.object(["display_match": .object(["status": .string("unavailable")])]))
    let unsupported = StreamPlayback(.object(["display_match": .object(["status": .string("unsupported")])]))
    let matched = StreamPlayback(.object([
        "display_match": .object(["status": .string("matched"), "width": .integer(1920), "height": .integer(1080)]),
        "target_fps": .number(60000.0 / 1001)
    ]))
    #expect(manual.displayMatchMessage == nil)
    #expect(unavailable.displayMatchMessage == AppText("Kodi did not report its display mode. Using manual stream settings."))
    #expect(unsupported.displayMatchMessage == AppText("The Kodi display mode is unsupported. Using manual stream settings."))
    #expect(matched.displayMatchMessage?.contains("1920 × 1080") == true)
    #expect(matched.displayMatchMessage?.contains((59.94).formatted()) == true)
}

@Test func streamingMenuLabelsReportSelectedTracks() {
    let playing = StreamPlayback(.object(["tracks": .array([
        .object(["id": .integer(1), "type": .string("audio"), "label": .string("Original"), "selected": .bool(false)]),
        .object(["id": .integer(2), "type": .string("audio"), "label": .string("English"), "selected": .bool(true)]),
        .object(["id": .integer(1), "type": .string("sub"), "label": .string("English CC"), "selected": .bool(true)])
    ])]))
    #expect(playing.trackMenuTitle(kind: "audio") == "English")
    #expect(playing.trackMenuTitle(kind: "sub") == "English CC")
    #expect(StreamPlayback(.object([:])).trackMenuTitle(kind: "sub") == AppText("Off"))
}

@Test @MainActor func filePickerLabelsMatchActiveKodiQueueSetting() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let player = root.appendingPathComponent("player")
    try FileManager.default.createDirectory(at: player, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let backendScript = player.appendingPathComponent("application.py")
    let result = #"{"ok":true,"status":"started","output":"hls","playback":{"title":"Film"}}"#
    try Data("print('\(result)')".utf8).write(to: backendScript)
    let backend = BackendClient(python: RuntimeDiscovery.python() ?? URL(fileURLWithPath: "/usr/bin/python3"),
                                resources: root, stateDirectory: root)
    let model = AppModel(backend: backend)
    model.phase = .ready
    try model.document.set(.string("append"), at: "preferences.new_files")
    #expect(model.openMovieTitle == AppText("Open File…"))
    #expect(model.openMoviePrompt == AppText("Open"))

    await model.refreshStatus()
    try #require(model.streamPlayback != nil)
    #expect(model.openMovieTitle == AppText("Add to Queue…"))
    #expect(model.openMoviePrompt == AppText("Add to Queue"))
    _ = NSApplication.shared
    #expect(NSHostingView(rootView: MainView(model: model)).fittingSize.width == 540)

    for action in ["replace", "ask"] {
        try model.document.set(.string(action), at: "preferences.new_files")
        #expect(model.openMovieTitle == AppText("Open File…"))
        #expect(model.openMoviePrompt == AppText("Open"))
    }
}

@Test func kodiConnectionShowsOnlyMeasuredValues() throws {
    let playing = StreamPlayback(.object([
        "connection": .object([
            "reachable": .bool(true),
            "response_ms": .number(8.4),
            "sent_mbps": .number(6.7)
        ])
    ]))
    let connection = try #require(playing.connection)
    #expect(connection.reachable)
    #expect(connection.responseMilliseconds == 8.4)
    #expect(connection.sentMbps == 6.7)
    let offline = StreamPlayback(.object(["connection": .object([
        "reachable": .bool(false),
        "response_ms": .number(-1)
    ])]))
    #expect(offline.connection?.reachable == false)
    #expect(offline.connection?.responseMilliseconds == nil)
    #expect(offline.connection?.sentMbps == nil)
}
