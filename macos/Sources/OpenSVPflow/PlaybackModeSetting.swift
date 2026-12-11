import OpenSVPflowCore

enum FrameRateSetting: String {
    case playback = "playback.fps"
    case stream = "stream.fps"

    func isVisible(in document: JSONValue) -> Bool {
        let streams = document.value(at: "stream.output") == .string("hls")
        switch self {
        case .stream: return streams
        case .playback: return !streams && document.value(at: "playback.rate") == .string("fixed")
        }
    }
}

enum PlaybackModeSetting: String {
    case exact = "playback.exact"
    case fastLevel = "playback.fast_level"

    static let custom = JSONValue.string("custom")
    private static let stages = ["super", "analyse", "smooth"]

    func value(in document: JSONValue) -> JSONValue {
        switch self {
        case .exact:
            guard let exact = nativeValue("analyse.exact", in: document) else {
                return .bool(document["legacy"] == nil || document.value(at: "interpolation.backend") == .string("cpu"))
            }
            switch exact {
            case .bool(let value): return .bool(value)
            case .number(let value): return .bool(value != 0)
            case .integer(let value): return .bool(value != 0)
            case .string(let value): return .bool(!value.isEmpty)
            case .array(let value): return .bool(!value.isEmpty)
            case .object(let value): return .bool(!value.isEmpty)
            case .null: return .bool(false)
            }
        case .fastLevel:
            let levels = Set(Self.stages.map { stage in
                let value = nativeValue("\(stage).fast", in: document)
                let level = value?.number.flatMap { Int(exactly: $0.rounded(.towardZero)) } ?? (value?.boolean == true ? 1 : 0)
                return min(3, max(0, level))
            })
            return levels.count == 1 ? .number(Double(levels.first ?? 0)) : Self.custom
        }
    }

    func set(_ value: JSONValue, in document: inout JSONValue) throws {
        switch self {
        case .exact:
            guard value.boolean != nil else { throw JSONValueError.invalidPath(rawValue) }
            try document.set(value, at: "interpolation.native.analyse.exact")
        case .fastLevel:
            guard let number = value.number, let level = Int(exactly: number), (0...3).contains(level) else {
                throw JSONValueError.invalidPath(rawValue)
            }
            for stage in Self.stages {
                try document.set(value, at: "interpolation.native.\(stage).fast")
            }
        }
    }

    private func nativeValue(_ path: String, in document: JSONValue) -> JSONValue? {
        document.value(at: "interpolation.native.\(path)") ?? document.value(at: "legacy.settings.native.\(path)")
    }
}
