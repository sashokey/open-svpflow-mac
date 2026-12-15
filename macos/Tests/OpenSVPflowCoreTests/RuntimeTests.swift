import Darwin
import Foundation
import Testing
@testable import OpenSVPflowCore

@Test(arguments: [0, 1, 32_767, 32_768, 32_769, 65_537])
func slicedInputRoundTripsAcrossPipeBoundaries(size: Int) async throws {
    let bytes = Data((0..<(size + 8)).map { UInt8(truncatingIfNeeded: $0) })
    let input = bytes[5..<(5 + size)]
    let result = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/bin/cat"),
                                              arguments: [], input: input, timeout: 5)
    #expect(result.output == input)
    #expect(result.exitCode == 0)
    #expect(result.diagnostics.isEmpty)
}

@Test(arguments: [0, 1])
func combinedLimitIncludesTheLastByte(extra: Int) async throws {
    let program = """
    import sys
    sys.stdout.buffer.write(b'x' * 2097151)
    sys.stderr.buffer.write(b'y' * (1 + int(sys.argv[1])))
    """
    do {
        let result = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                                                  arguments: ["-c", program, String(extra)], input: Data(), timeout: 8)
        #expect(extra == 0)
        #expect(result.exitCode == 0)
        #expect(result.output.count == 2_097_151)
        #expect(result.diagnostics == Data([121]))
    } catch ProcessFailure.outputLimit {
        #expect(extra == 1)
    }
}

@Test func subprocessReturnsJSONWithoutLaunchingShell() async throws {
    let result = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/printf"), arguments: ["%s", "{\"ok\":true,\"message\":\"A film's path\"}"], input: Data(), timeout: 2)
    let json = try JSONValue.parse(result.output)
    #expect(json["ok"] == .bool(true))
    #expect(json["message"] == .string("A film's path"))
    #expect(result.exitCode == 0)
}

@Test func subprocessUsesPipesAndDrainsBothOutputsWhileWritingInput() async throws {
    let program = """
    import os, stat, sys
    assert all(stat.S_ISFIFO(os.fstat(fd).st_mode) for fd in (0, 1, 2))
    sys.stderr.buffer.write(b'e' * 262144)
    sys.stdout.buffer.write(sys.stdin.buffer.read())
    """
    let input = Data(repeating: 42, count: 262_144)
    let result = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                                              arguments: ["-c", program], input: input, timeout: 5)
    #expect(result.exitCode == 0)
    #expect(result.output == input)
    #expect(result.diagnostics == Data(repeating: 101, count: 262_144))
}

@Test func subprocessLimitsCombinedOutputFromBothPipes() async {
    let program = "import sys; sys.stdout.buffer.write(b'a' * 1100000); sys.stderr.buffer.write(b'b' * 1100000)"
    await #expect(throws: ProcessFailure.self) {
        try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                                     arguments: ["-c", program], input: Data(), timeout: 5)
    }
}

@Test func subprocessTimeoutTerminatesItsChild() async throws {
    let clock = ContinuousClock()
    let start = clock.now
    await #expect(throws: ProcessFailure.self) {
        try await BoundedProcess.run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["10"], input: Data(), timeout: 0.1)
    }
    #expect(clock.now - start < .seconds(4))
}

@Test func concurrentReadersObservePermanentCancellation() async {
    let cancellation = ProcessCancellation()
    #expect(!cancellation.isCancelled)
    await withTaskGroup(of: Void.self) { group in
        for _ in 0..<8 {
            group.addTask {
                let before = cancellation.isCancelled
                await Task.yield()
                let after = cancellation.isCancelled
                #expect(!before || after)
                cancellation.cancel()
                #expect(cancellation.isCancelled)
            }
        }
    }
    #expect(cancellation.isCancelled)
    cancellation.cancel()
    #expect(cancellation.isCancelled)
    #expect(!ProcessCancellation().isCancelled)
}

@Test func alreadyCancelledTaskStopsBeforeProcessLaunch() async {
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await BoundedProcess.run(executable: URL(fileURLWithPath: "/missing-executable"),
                                            arguments: [], input: Data(), timeout: 2)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
}

@Test func cancellationStopsBoundedSubprocess() async throws {
    let marker = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: marker) }
    let program = """
    import os, sys, time
    with open(sys.argv[1], 'x') as marker:
        marker.write(str(os.getpid()))
    time.sleep(20)
    """
    let task = Task {
        try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                                     arguments: ["-c", program, marker.path], input: Data(), timeout: 10)
    }
    defer { task.cancel() }
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    var child: pid_t?
    while child == nil && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
        child = (try? String(contentsOf: marker, encoding: .utf8)).flatMap { pid_t($0) }
    }
    let pid = try #require(child)
    try #require(kill(pid, 0) == 0)
    task.cancel()
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    let terminated = kill(pid, 0) == -1 && errno == ESRCH
    #expect(terminated)
}

@Test func installerCopiesOnlyBundledTemplateIntoPrivateExecutableFile() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let resources = root.appendingPathComponent("Resources")
    let state = root.appendingPathComponent("State")
    try FileManager.default.createDirectory(at: resources.appendingPathComponent("player"), withIntermediateDirectories: true)
    let original = Data("#!/bin/bash\nprintf 'fixture only'\n".utf8)
    try original.write(to: resources.appendingPathComponent("player/install-homebrew.command"))
    let script = try InstallerTemplate.prepare(kind: "homebrew", resources: resources, stateDirectory: state)
    #expect(try Data(contentsOf: script) == original)
    #expect(script.path.hasPrefix(state.path + "/"))
    let attributes = try FileManager.default.attributesOfItem(atPath: script.path)
    #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o700)
    #expect(throws: ProcessFailure.self) {
        try InstallerTemplate.prepare(kind: "../escape", resources: resources, stateDirectory: state)
    }
}

@Test func pythonDiscoveryUsesVspipeInterpreterWithoutExecutingIt() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let bin = root.appendingPathComponent("bin")
    try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
    let interpreter = bin.appendingPathComponent("python3.15")
    try Data().write(to: interpreter)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: interpreter.path)
    try Data(("#!" + interpreter.path + "\n").utf8).write(to: bin.appendingPathComponent("vspipe"))
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: bin.appendingPathComponent("vspipe").path)
    #expect(RuntimeDiscovery.python(prefix: root, environment: [:]) == interpreter)
}
