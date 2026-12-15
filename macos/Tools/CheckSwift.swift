import Foundation
import SwiftParser
import SwiftSyntax

func reject(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: Swift policy: \(message)\n".utf8))
    exit(1)
}

func checkCompilerFlags(_ flags: [String], origin: String) {
    for (index, flag) in flags.enumerated() {
        if (flag == "-swift-version" && flags.dropFirst(index + 1).first != "6") ||
            (flag.hasPrefix("-swift-version=") && flag != "-swift-version=6") {
            reject("\(origin): Swift 6 is required")
        }
        if flag == "-suppress-warnings" || flag == "-no-warnings-as-errors" || flag.hasPrefix("-Wwarning") {
            reject("\(origin): disallowed compiler flag \(flag)")
        }
    }
}

func checkTarget(_ target: [String: Any]) {
    let name = target["name"] as? String ?? "unknown"
    let origin = "Package.swift: \(name)"
    let settings = target["settings"] as? [[String: Any]] ?? []
    var enforcesWarnings = false
    for setting in settings where setting["tool"] as? String == "swift" {
        guard let kind = setting["kind"] as? [String: [String: Any]] else {
            reject("\(origin): invalid Swift setting")
        }
        if let all = kind["treatAllWarnings"] {
            guard all["_0"] as? String == "error" else { reject("\(origin): warnings downgraded") }
            if setting["condition"] == nil { enforcesWarnings = true }
        }
        if let group = kind["treatWarning"], group["_1"] as? String != "error" {
            reject("\(origin): warning group downgraded")
        }
        if let mode = kind["swiftLanguageMode"], mode["_0"] as? String != "6" {
            reject("\(origin): Swift 6 is required")
        }
        if let unsafe = kind["unsafeFlags"] {
            guard let flags = unsafe["_0"] as? [String] else { reject("\(origin): invalid compiler flags") }
            checkCompilerFlags(flags, origin: origin)
        }
    }
    guard enforcesWarnings else { reject("\(origin): all warnings must be errors unconditionally") }
}

func xcrun(_ arguments: [String]) throws -> Data {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    process.arguments = arguments
    process.standardOutput = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { reject("xcrun \(arguments[0]) failed") }
    return data
}

func checkManifest(root: URL, work: URL) throws {
    let data = try xcrun(["swift", "package", "--package-path", root.path, "--disable-sandbox",
                          "--cache-path", work.appending(path: "Cache").path,
                          "--security-path", work.appending(path: "Security").path,
                          "--config-path", work.appending(path: "Config").path,
                          "--scratch-path", work.appending(path: "Manifest").path, "dump-package"])
    guard let package = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let targets = package["targets"] as? [[String: Any]],
          package["swiftLanguageVersions"] as? [String] == ["6"] else {
        reject("Package.swift must select Swift 6")
    }
    for target in targets where target["type"] as? String != "plugin" {
        checkTarget(target)
    }
}

struct Exception: Decodable, Hashable {
    let file: String
    let declaration: String
    let kind: String
}

func declaration(containing node: some SyntaxProtocol) -> String {
    var headers: [String] = []
    var parent = node.parent
    while let current = parent {
        if current.is(DeclSyntax.self) && !current.is(IfConfigDeclSyntax.self) {
            let header = current.tokens(viewMode: .sourceAccurate).prefix { $0.tokenKind != .leftBrace }
            headers.append(header.map(\.description).joined().trimmingCharacters(in: .whitespacesAndNewlines))
        }
        parent = current.parent
    }
    return headers.reversed().joined(separator: " / ")
}

final class SourceCheck: SyntaxVisitor {
    let file: String
    var exceptions: [Exception] = []

    init(file: String) {
        self.file = file
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        switch node.attributeName.trimmedDescription {
        case "unchecked":
            record("@unchecked Sendable", node)
        case "preconcurrency":
            record("@preconcurrency", node)
        case "diagnose":
            let arguments = node.arguments?.as(LabeledExprListSyntax.self)
            let level = arguments?.first { $0.label?.text == "as" }?.expression.trimmedDescription
            if level != "error" {
                reject("\(file): warning override in \(declaration(containing: node))")
            }
        default:
            break
        }
        return .visitChildren
    }

    override func visit(_ node: DeclModifierSyntax) -> SyntaxVisitorContinueKind {
        if node.name.text == "nonisolated" && node.detail?.detail.text == "unsafe" {
            record("nonisolated(unsafe)", node)
        }
        return .visitChildren
    }

    private func record(_ kind: String, _ node: some SyntaxProtocol) {
        exceptions.append(Exception(file: file, declaration: declaration(containing: node), kind: kind))
    }
}

func checkSources(root: URL, paths: [String]) throws {
    let data = try Data(contentsOf: root.appending(path: "SwiftExceptions.json"))
    let approvals = try JSONDecoder().decode([Exception].self, from: data)
    var unused = Set(approvals)
    guard unused.count == approvals.count else { reject("duplicate approval in SwiftExceptions.json") }
    for path in paths {
        let source = try String(contentsOfFile: path, encoding: .utf8)
        let check = SourceCheck(file: String(path.dropFirst(root.path.count + 1)))
        check.walk(Parser.parse(source: source))
        for item in check.exceptions where unused.remove(item) == nil {
            reject("\(item.file): unapproved \(item.kind) in \(item.declaration)")
        }
    }
    if let stale = unused.first {
        reject("\(stale.file): unused \(stale.kind) approval for \(stale.declaration)")
    }
}

guard CommandLine.arguments.count > 4 else {
    reject("Expected package directory, output, plugin API, plugin and source paths")
}
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
let work = output.deletingLastPathComponent()
let pluginAPI = CommandLine.arguments[3]
let plugin = CommandLine.arguments[4]
do {
    let flags = ProcessInfo.processInfo.environment["OTHER_SWIFT_FLAGS"] ?? ""
    checkCompilerFlags(flags.split(whereSeparator: \.isWhitespace).map(String.init), origin: "OTHER_SWIFT_FLAGS")
    try checkManifest(root: root, work: work)
    _ = try xcrun(["swiftc", "-typecheck", "-parse-as-library", "-swift-version", "6", "-warnings-as-errors",
                   "-package-description-version", "6.2.0", "-I", pluginAPI,
                   "-module-cache-path", work.appending(path: "Modules").path, plugin])
    let checker = CommandLine.arguments[0]
    try checkSources(root: root, paths: [checker] + CommandLine.arguments.dropFirst(4))
    try "#if swift(<6.0)\n#error(\"Swift policy requires Swift 6\")\n#endif\n"
        .write(to: output, atomically: true, encoding: .utf8)
} catch {
    reject(error.localizedDescription)
}
