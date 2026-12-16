import Foundation
import SwiftParser
import SwiftSyntax

func reject(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: Swift policy: \(message)\n".utf8))
    exit(1)
}

let safetyFlags = ["-strict-concurrency=complete", "-require-explicit-sendable", "-enforce-exclusivity=checked"]

func checkCompilerFlags(_ flags: [String], origin: String) {
    for (index, flag) in flags.enumerated() {
        if (flag == "-swift-version" && flags.dropFirst(index + 1).first != "6") ||
            (flag.hasPrefix("-swift-version=") && flag != "-swift-version=6") {
            reject("\(origin): Swift 6 is required")
        }
        if flag.hasPrefix("-strict-concurrency") && flag != "-strict-concurrency=complete" {
            reject("\(origin): complete concurrency checking is required")
        }
        if flag.hasPrefix("-enforce-exclusivity") && flag != "-enforce-exclusivity=checked" {
            reject("\(origin): checked exclusivity is required")
        }
        if flag == "-suppress-warnings" || flag == "-no-warnings-as-errors" || flag.hasPrefix("-Wwarning")
            || flag.hasPrefix("-strict-memory-safety:") || flag.hasPrefix("-disable-") || flag == "-Ounchecked"
            || flag.hasPrefix("@") || flag == "-Xfrontend" {
            reject("\(origin): disallowed compiler flag \(flag)")
        }
    }
}

struct Manifest: Decodable {
    let swiftLanguageVersions: [String]
    let targets: [Target]

    struct Target: Decodable {
        let name: String
        let type: String
        let settings: [Setting]
    }

    struct Setting: Decodable {
        struct Condition: Decodable {}
        enum Kind: Decodable {
            case strictMemorySafety
            case treatAllWarnings(String)
            case treatWarning(String, String)
            case swiftLanguageMode(String)
            case enableUpcomingFeature(String)
            case unsafeFlags([String])
            case define(String)
        }
        let tool: String
        let kind: Kind
        let condition: Condition?
    }
}

func checkTarget(_ target: Manifest.Target) {
    let origin = "Package.swift: \(target.name)"
    var enforcesWarnings = false
    var enforcesMemorySafety = false
    var explicitExistentials = false
    var missingFlags = Set(safetyFlags)
    for setting in target.settings where setting.tool == "swift" {
        switch setting.kind {
        case .strictMemorySafety:
            if setting.condition == nil { enforcesMemorySafety = true }
        case .treatAllWarnings(let level):
            guard level == "error" else { reject("\(origin): warnings downgraded") }
            if setting.condition == nil { enforcesWarnings = true }
        case .treatWarning(_, let level):
            guard level == "error" else { reject("\(origin): warning group downgraded") }
        case .swiftLanguageMode(let mode):
            guard mode == "6" else { reject("\(origin): Swift 6 is required") }
        case .enableUpcomingFeature(let feature):
            if feature == "ExistentialAny" && setting.condition == nil { explicitExistentials = true }
        case .unsafeFlags(let flags):
            checkCompilerFlags(flags, origin: origin)
            if setting.condition == nil { missingFlags.subtract(flags) }
        case .define:
            break
        }
    }
    if let missing = missingFlags.sorted().first { reject("\(origin): missing unconditional \(missing)") }
    guard explicitExistentials else { reject("\(origin): ExistentialAny is required unconditionally") }
    guard enforcesMemorySafety else { reject("\(origin): strict memory safety is required unconditionally") }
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
    guard let package = try? JSONDecoder().decode(Manifest.self, from: data),
          package.swiftLanguageVersions == ["6"] else {
        reject("Package.swift must select Swift 6")
    }
    for target in package.targets where target.type != "plugin" {
        checkTarget(target)
    }
}

struct Exception: Decodable, Hashable {
    let file: String
    let declaration: String
    let kind: String
}

struct Approval: Decodable {
    let operation: Exception

    private enum CodingKeys: String, CodingKey {
        case reason
    }

    init(from decoder: any Decoder) throws {
        operation = try Exception(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let reason = try container.decodeIfPresent(String.self, forKey: .reason)
        guard reason?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            reject("\(operation.file): missing justification for \(operation.kind)")
        }
    }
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
        case "unsafe", "safe":
            reject("\(file): disallowed \(node.trimmedDescription) in \(declaration(containing: node))")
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

    override func visit(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
        if token.tokenKind == .exclamationMark, let parent = token.parent,
           parent.is(ForceUnwrapExprSyntax.self) || parent.is(ImplicitlyUnwrappedOptionalTypeSyntax.self)
            || parent.is(AsExprSyntax.self) || parent.is(UnresolvedAsExprSyntax.self)
            || parent.is(TryExprSyntax.self) || parent.is(InitializerDeclSyntax.self) {
            reject("\(file): forced operation in \(declaration(containing: token))")
        }
        if token.tokenKind == .keyword(.Any) {
            reject("\(file): type erasure through Any in \(declaration(containing: token))")
        }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.declName.baseName.text
        let key = node.parent?.as(FunctionCallExprSyntax.self)?.arguments.first?.label?.text
        switch (name, key) {
        case ("jsonObject", _), ("propertyList", _), ("unarchiveTopLevelObjectWithData", _),
             ("dictionaryRepresentation", _), ("object", "forKey"), ("dictionary", "forKey"),
             ("array", "forKey"), ("value", "forKey"), ("value", "forKeyPath"):
            reject("\(file): inferred Any from \(name) in \(declaration(containing: node))")
        default:
            return .visitChildren
        }
    }

    override func visit(_ node: UnsafeExprSyntax) -> SyntaxVisitorContinueKind {
        record(node.trimmedDescription, node)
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
    let approvals = try JSONDecoder().decode([Approval].self, from: data).map(\.operation)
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
    let flagsForTools = ["swiftc", "-typecheck", "-swift-version", "6", "-warnings-as-errors",
                         "-strict-memory-safety", "-enable-upcoming-feature", "ExistentialAny",
                         "-package-description-version", "6.2.0", "-module-cache-path", work.appending(path: "Modules").path] + safetyFlags
    let manifestAPI = URL(fileURLWithPath: pluginAPI).deletingLastPathComponent().appending(path: "ManifestAPI")
    let manifest = root.appending(path: "Package.swift").path
    _ = try xcrun(flagsForTools + ["-I", manifestAPI.path, manifest])
    _ = try xcrun(flagsForTools + ["-parse-as-library", "-I", pluginAPI, plugin])
    let checker = CommandLine.arguments[0]
    try checkSources(root: root, paths: [manifest, checker] + CommandLine.arguments.dropFirst(4))
    try "#if swift(<6.0)\n#error(\"Swift policy requires Swift 6\")\n#endif\n"
        .write(to: output, atomically: true, encoding: .utf8)
} catch {
    reject(error.localizedDescription)
}
