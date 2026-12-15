import Foundation
import OpenSVPflowCore
import Testing
@testable import OpenSVPflow

@Test(.enabled(if: ProcessInfo.processInfo.environment["OPEN_SVPFLOW_FIXTURE"] != nil))
@MainActor func signedResourcesPlayFromTheLauncher() async throws {
    let path = try #require(ProcessInfo.processInfo.environment["OPEN_SVPFLOW_FIXTURE"])
    let fixture = URL(fileURLWithPath: path)
    let movie = fixture.appendingPathComponent("motion.y4m")
    let state = fixture.appendingPathComponent("state")
    let model = AppModel(resources: fixture.appendingPathComponent("Resources"), stateDirectory: state)
    await model.prepare()
    try #require(model.phase == .ready)
    model.edit("preferences.after_start", value: .string("keep_open"))
    model.edit("interpolation.backend", value: .string("cpu"))
    model.edit("playback.rate", value: .string("fixed"))
    model.edit("playback.fps", value: .string("48"))
    model.edit("playback.exact", value: .bool(false))
    model.edit("playback.fast_level", value: .number(1))
    try #require(await model.flushSettings())
    model.enqueue([movie])
    let deadline = ContinuousClock.now.advanced(by: .seconds(25))
    while model.busy && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(50))
    }
    try #require(!model.busy && !model.showError)
    await model.refreshStatus()
    #expect(model.playbackActive)
    #expect(model.playbackStatus?.title == movie.lastPathComponent)
    #expect(model.playbackStatus?.interpolation == true)
    #expect(model.playbackStatus?.targetFPS == 48)
    #expect(model.settingValue("playback.exact") == .bool(false))
    #expect(model.settingValue("playback.fast_level") == .number(1))
    while model.playbackActive && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(200))
        await model.refreshStatus()
    }
    #expect(!model.playbackActive)
    #expect(!model.showInterpolationFailure)
    #expect(!model.showError)
}
