import Darwin
import Foundation

public struct PlaybackFailure: LocalizedError, Sendable {
    public let id: String
    public let title: String
    public let message: String
    public let rateError: Bool
    public var errorDescription: String? { message }
}

public enum ProcessFailure: LocalizedError, Sendable {
    case timeout
    case outputLimit
    case invalidInstaller
    case missingTemplate
    case backend(String)
    case invalidSetting(path: String, message: String)

    public var errorDescription: String? {
        switch self {
        case .timeout: "The operation took too long. You can retry."
        case .outputLimit: "The operation returned too much diagnostic output."
        case .invalidInstaller: "Unknown installation operation."
        case .missingTemplate: "The bundled installation instructions are missing. Download a complete application package."
        case .backend(let message), .invalidSetting(_, let message): message
        }
    }
}

public struct ProcessOutput: Sendable {
    public let output: Data
    public let diagnostics: Data
    public let exitCode: Int32
}

private final class ProcessCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    func cancel() { lock.withLock { cancelled = true } }
    var isCancelled: Bool { lock.withLock { cancelled } }
}

private struct ProcessPipes {
    private let input = Pipe()
    let output = Pipe()
    let diagnostics = Pipe()
    private var inputOffset = 0
    private var inputClosed = false

    func connect(to process: Process) throws {
        let inputDescriptor = input.fileHandleForWriting.fileDescriptor
        guard fcntl(inputDescriptor, F_SETNOSIGPIPE, 1) != -1 else { throw Self.ioError() }
        try Self.makeNonblocking(inputDescriptor)
        try Self.makeNonblocking(output.fileHandleForReading.fileDescriptor)
        try Self.makeNonblocking(diagnostics.fileHandleForReading.fileDescriptor)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = diagnostics
    }

    mutating func writeAvailable(_ data: Data) throws -> Bool {
        guard !inputClosed else { return false }
        guard inputOffset < data.count else { closeInput(); return true }
        let count = data.withUnsafeBytes { bytes in
            Darwin.write(input.fileHandleForWriting.fileDescriptor, bytes.baseAddress?.advanced(by: inputOffset),
                         min(bytes.count - inputOffset, 32_768))
        }
        if count < 0 {
            switch errno {
            case EPIPE: closeInput(); return true
            case EAGAIN, EINTR: return false
            default: throw Self.ioError()
            }
        }
        inputOffset += count
        if inputOffset == data.count { closeInput() }
        return count > 0
    }

    static func readAvailable(_ pipe: Pipe, buffer: inout [UInt8], into data: inout Data, remaining: Int) throws -> Bool {
        let count = buffer.withUnsafeMutableBytes { bytes in
            Darwin.read(pipe.fileHandleForReading.fileDescriptor, bytes.baseAddress, bytes.count)
        }
        if count < 0 {
            if errno == EAGAIN || errno == EINTR { return false }
            throw ioError()
        }
        guard count <= remaining else { throw ProcessFailure.outputLimit }
        data.append(contentsOf: buffer.prefix(count))
        return count > 0
    }

    mutating func close() {
        closeInput()
        try? output.fileHandleForReading.close()
        try? diagnostics.fileHandleForReading.close()
    }

    private mutating func closeInput() {
        try? input.fileHandleForWriting.close()
        inputClosed = true
    }

    private static func makeNonblocking(_ descriptor: Int32) throws {
        let flags = fcntl(descriptor, F_GETFL)
        guard flags != -1, fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) != -1 else { throw ioError() }
    }

    private static func ioError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}

public enum BoundedProcess {
    private static let outputLimit = 2_097_152
    private static let pollInterval = Duration.milliseconds(20)

    public static func run(executable: URL, arguments: [String], input: Data, timeout: TimeInterval, environment: [String: String]? = nil) async throws -> ProcessOutput {
        let cancellation = ProcessCancellation()
        return try await withTaskCancellationHandler {
            try await Task.detached {
                var pipes = ProcessPipes()
                defer { pipes.close() }
                let process = Process()
                process.executableURL = executable
                process.arguments = arguments
                try pipes.connect(to: process)
                var processEnvironment = environment ?? ProcessInfo.processInfo.environment
                processEnvironment["HOMEBREW_NO_AUTO_UPDATE"] = "1"
                processEnvironment["HOMEBREW_NO_ANALYTICS"] = "1"
                processEnvironment["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
                processEnvironment["PYTHONDONTWRITEBYTECODE"] = "1"
                process.environment = processEnvironment
                if cancellation.isCancelled { throw CancellationError() }
                try process.run()
                do {
                    return try await exchange(input, through: &pipes, with: process, timeout: timeout, cancellation: cancellation)
                } catch {
                    await terminate(process)
                    throw error
                }
            }.value
        } onCancel: {
            cancellation.cancel()
        }
    }

    private static func exchange(_ input: Data, through pipes: inout ProcessPipes, with process: Process,
                                 timeout: TimeInterval, cancellation: ProcessCancellation) async throws -> ProcessOutput {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        var output = Data()
        var diagnostics = Data()
        var buffer = [UInt8](repeating: 0, count: 32_768)
        while true {
            if cancellation.isCancelled { throw CancellationError() }
            if ProcessInfo.processInfo.systemUptime >= deadline { throw ProcessFailure.timeout }
            let isRunning = process.isRunning
            let wroteInput = isRunning ? try pipes.writeAvailable(input) : false
            let readOutput = try ProcessPipes.readAvailable(pipes.output, buffer: &buffer, into: &output,
                                                           remaining: outputLimit - diagnostics.count - output.count)
            let readDiagnostics = try ProcessPipes.readAvailable(pipes.diagnostics, buffer: &buffer, into: &diagnostics,
                                                                remaining: outputLimit - diagnostics.count - output.count)
            if !wroteInput && !readOutput && !readDiagnostics {
                if !isRunning { break }
                try await Task.sleep(for: pollInterval)
            }
        }
        return ProcessOutput(output: output, diagnostics: diagnostics, exitCode: process.terminationStatus)
    }

    private static func terminate(_ process: Process) async {
        guard process.isRunning else { return }
        process.terminate()
        let grace = ProcessInfo.processInfo.systemUptime + 1
        while process.isRunning && ProcessInfo.processInfo.systemUptime < grace { try? await Task.sleep(for: pollInterval) }
        if process.isRunning {
            kill(process.processIdentifier, SIGKILL)
            process.waitUntilExit()
        }
    }
}

public enum RuntimeDiscovery {
    public static func brew(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        executable("brew", prefix: URL(fileURLWithPath: "/opt/homebrew"), environment: environment)
    }

    public static func python(prefix: URL = URL(fileURLWithPath: "/opt/homebrew"), environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        if let pipe = executable("vspipe", prefix: prefix, environment: environment),
           let data = try? Data(contentsOf: pipe),
           let header = String(data: data.prefix(4096), encoding: .utf8)?.split(separator: "\n").first,
           header.hasPrefix("#!") {
            let interpreter = String(header.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            let candidate = URL(fileURLWithPath: interpreter)
            if interpreter.hasPrefix("/"), !interpreter.contains(" "), candidate.lastPathComponent.hasPrefix("python"), FileManager.default.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return executable("python3", prefix: prefix, environment: environment)
    }

    private static func executable(_ name: String, prefix: URL, environment: [String: String]) -> URL? {
        let paths = [prefix.appendingPathComponent("bin").path] + (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        return paths.lazy.filter { $0.hasPrefix("/") }.map { URL(fileURLWithPath: $0).appendingPathComponent(name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }
}

public enum InstallerTemplate {
    public static func prepare(kind: String, resources: URL, stateDirectory: URL) throws -> URL {
        guard ["homebrew", "dependencies"].contains(kind) else { throw ProcessFailure.invalidInstaller }
        let source = resources.appendingPathComponent("player/install-" + kind + ".command")
        guard let data = try? Data(contentsOf: source) else { throw ProcessFailure.missingTemplate }
        let directory = stateDirectory.appendingPathComponent("Install-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let destination = directory.appendingPathComponent("Install.command")
        try data.write(to: destination, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: destination.path)
        return destination
    }
}

public struct BackendClient: Sendable {
    public let python: URL
    public let resources: URL
    public let stateDirectory: URL

    public init(python: URL, resources: URL, stateDirectory: URL) {
        self.python = python
        self.resources = resources
        self.stateDirectory = stateDirectory
    }

    public func call(_ command: String, request: JSONValue = .object([:]), timeout: TimeInterval = 15) async throws -> JSONValue {
        let script = resources.appendingPathComponent("player/application.py")
        let arguments = ["-B", script.path, command, "--state-dir", stateDirectory.path, "--bundle-root", resources.path]
        let result = try await BoundedProcess.run(executable: python, arguments: arguments, input: try request.encoded(), timeout: timeout)
        let value: JSONValue
        do { value = try JSONValue.parse(result.output) }
        catch {
            let diagnostics = String(data: result.diagnostics, encoding: .utf8) ?? ""
            throw ProcessFailure.backend(diagnostics.isEmpty ? "The playback helper returned an unreadable response." : String(diagnostics.suffix(4096)))
        }
        guard result.exitCode == 0, value["ok"]?.boolean == true else {
            let message = value["message"]?.string ?? "The playback helper could not complete the operation."
            if let id = value["failure_id"]?.string {
                throw PlaybackFailure(id: id, title: value["file_title"]?.string ?? "", message: message,
                                      rateError: value["rate_error"]?.boolean == true)
            }
            if command == "settings-save", let path = value["field"]?.string {
                throw ProcessFailure.invalidSetting(path: path, message: message)
            }
            throw ProcessFailure.backend(message)
        }
        return value
    }
}
