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

@Test func diagnosticPreservesLiteralFormatMarkers() {
    let message = "A readable local movie file is required: 100% %@.mov"
    #expect(AppDiagnostic(message) == message)
}

@Test func numericInputKeepsIntermediateTextOutOfSettingsAndUsesLocalDecimals() throws {
    let width = try SettingDescriptor(.object([
        "path": .string("interpolation.mv_coarsewidth"), "label": .string("Width"), "kind": .string("integer"),
        "min": .number(0), "max": .number(16384), "step": .number(1)
    ]))
    let input = SettingNumberFormat(width).locale(Locale(identifier: "en_US"))
    for draft in ["", "-1", "16385", "64.5"] {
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

@Test(arguments: [0.0, 9.0])
func differentCounterWindowsNeverShareOneCaption(sharedSeconds: Double) throws {
    let status = try #require(PlaybackStatus(.object([
        "output_drops": .number(6), "decoder_drops": .number(18), "window_seconds": .number(sharedSeconds),
        "counter_seconds": .object(["output_drops": .number(9), "decoder_drops": .number(4)])
    ])))
    #expect(status.windowSeconds == nil)
    #expect(status.outputDrops == 6)
    #expect(status.decoderDrops == 18)
    #expect(status.outputWindowSeconds == 9)
    #expect(status.decoderWindowSeconds == 4)
    #expect(status.displayWindowSeconds == nil)
}

@Test func counterWindowsStayWithTheirCounts() throws {
    let shared = try #require(PlaybackStatus(.object([
        "output_drops": .number(0), "decoder_drops": .number(0), "window_seconds": .number(9)
    ])))
    #expect(shared.windowSeconds == 9)
    #expect(shared.outputWindowSeconds == nil && shared.decoderWindowSeconds == nil)
    let partial = try #require(PlaybackStatus(.object([
        "decoder_drops": .number(0), "display_delays": .number(1), "window_seconds": .number(9),
        "counter_seconds": .object(["output_drops": .number(9), "decoder_drops": .number(0), "display_delays": .number(4)])
    ])))
    #expect(partial.windowSeconds == nil)
    #expect(partial.decoderDrops == 0)
    #expect(partial.outputWindowSeconds == nil && partial.decoderWindowSeconds == nil)
    #expect(partial.displayWindowSeconds == 4)
}

@Test @MainActor func statusButtonExcludesOnlyItsOwnWindow() throws {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                          styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    let content = try #require(window.contentView)
    let container = NSView()
    let button = NSButton()
    content.addSubview(container)
    #expect(!ApplicationDelegate.containsStatusButton(button, in: window))
    container.addSubview(button)
    #expect(ApplicationDelegate.containsStatusButton(button, in: window))
    #expect(!ApplicationDelegate.containsStatusButton(nil, in: window))
    #expect(!window.isVisible)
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
    #expect(!window.isVisible)
    #expect(!window.styleMask.contains(.resizable))
    #expect(window.standardWindowButton(.zoomButton)?.isEnabled != true)
    #expect(window.collectionBehavior.contains(.fullScreenNone))
}

@Test @MainActor func mainWindowFitsLocalControlsWithFixedRate() async throws {
    _ = NSApplication.shared
    let fixture = try await SettingsFixture()
    defer { fixture.remove() }
    try await fixture.loadSchema()
    let model = fixture.model
    model.phase = .ready
    try model.document.set(.string("fixed"), at: "playback.rate")
    #expect(model.playbackFields.map(\.path) == ["playback.rate", "playback.fps", "playback.exact", "playback.fast_level"])
    let size = NSHostingView(rootView: MainView(model: model)).fittingSize
    #expect(size.width == 540)
    #expect(size.height > 0 && size.height <= 480)
}
