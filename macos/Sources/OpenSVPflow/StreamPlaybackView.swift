import OpenSVPflowCore
import SwiftUI

struct StreamPlayback: Equatable {
    struct Connection: Equatable {
        let reachable: Bool
        let responseMilliseconds: Double?
        let sentMbps: Double?

        init?(_ value: JSONValue) {
            guard let reachable = value["reachable"]?.boolean else { return nil }
            self.reachable = reachable
            responseMilliseconds = Self.measurement(value["response_ms"])
            sentMbps = Self.measurement(value["sent_mbps"])
        }

        private static func measurement(_ value: JSONValue?) -> Double? {
            guard let number = value?.number, number.isFinite, number >= 0 else { return nil }
            return number
        }
    }

    struct Track: Equatable, Identifiable {
        let id: Int
        let type: String
        let label: String
        let selected: Bool

        init?(_ value: JSONValue) {
            guard let number = value["id"]?.number, let id = Int(exactly: number), id > 0,
                  let type = value["type"]?.string, type == "audio" || type == "sub" else { return nil }
            self.id = id
            self.type = type
            let description = value["label"]?.string ?? ""
            label = description.isEmpty ? String(format: AppText("Track %lld"), Int64(id)) : description
            selected = value["selected"]?.boolean == true
        }
    }

    let title: String
    let position: Double
    let duration: Double
    let paused: Bool
    let tracks: [Track]
    let connection: Connection?
    let displayMatchMessage: String?

    init(_ value: JSONValue) {
        title = value["title"]?.string ?? AppText("Now Playing")
        duration = Self.seconds(value["duration"])
        position = duration > 0 ? min(duration, Self.seconds(value["position"])) : Self.seconds(value["position"])
        paused = value["paused"]?.boolean == true
        tracks = value["tracks"]?.array.compactMap(Track.init) ?? []
        connection = value["connection"].flatMap(Connection.init)
        displayMatchMessage = Self.displayMatchMessage(value)
    }

    func trackMenuTitle(kind: String) -> String {
        tracks.first { $0.type == kind && $0.selected }?.label ?? AppText("Off")
    }

    private static func seconds(_ value: JSONValue?) -> Double {
        guard let number = value?.number, number.isFinite, (0...1_000_000_000).contains(number) else { return 0 }
        return number
    }

    private static func displayMatchMessage(_ playback: JSONValue) -> String? {
        guard let match = playback["display_match"] else { return nil }
        switch match["status"]?.string {
        case "matched":
            guard let width = match["width"]?.number.flatMap(Int.init(exactly:)), width > 0,
                  let height = match["height"]?.number.flatMap(Int.init(exactly:)), height > 0,
                  let fps = playback["target_fps"]?.number, fps.isFinite, fps > 0 else { return nil }
            return String(format: AppText("Kodi display: %@ × %@ at %@ Hz"), String(width), String(height),
                          fps.formatted(.number.precision(.fractionLength(0...3))))
        case "unavailable":
            return AppText("Kodi did not report its display mode. Using manual stream settings.")
        case "unsupported":
            return AppText("The Kodi display mode is unsupported. Using manual stream settings.")
        default:
            return nil
        }
    }
}

struct StreamPlaybackView: View {
    let model: AppModel
    let playback: StreamPlayback
    @State private var draftPosition: Double?

    private var disabled: Bool { model.controllingStream || model.busy }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(AppText("Kodi (HLS)"))
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text(playback.title)
                    .font(.system(size: 21, weight: .semibold))
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
            }
            Slider(value: Binding(get: { draftPosition ?? playback.position }, set: { draftPosition = $0 }),
                   in: 0...max(1, playback.duration)) {
                Text(AppText("Position"))
            } onEditingChanged: { editing in
                if !editing, let position = draftPosition {
                    model.sendStreamControl("seek", value: .number(position))
                    draftPosition = nil
                }
            }
            .labelsHidden()
            .disabled(disabled || playback.duration == 0)
            HStack {
                Text(time(draftPosition ?? playback.position))
                Spacer()
                if playback.duration > 0 { Text(time(playback.duration)) }
            }
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .font(.caption)
            HStack {
                Button(AppText(playback.paused ? "Play" : "Pause"), systemImage: playback.paused ? "play.fill" : "pause.fill") {
                    model.sendStreamControl("pause", value: .bool(!playback.paused))
                }
                Button(AppText("Stop"), systemImage: "stop.fill") { model.sendStreamControl("stop") }
            }
            .disabled(disabled)
            HStack {
                trackMenu("Audio track", kind: "audio", action: "audio")
                trackMenu("Subtitles", kind: "sub", action: "subtitle")
            }
            .disabled(disabled)
            if let connection = playback.connection {
                connectionStatus(connection)
            }
            if let message = playback.displayMatchMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: playback.title) { _, _ in draftPosition = nil }
    }

    private func connectionStatus(_ connection: StreamPlayback.Connection) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(connection.reachable ? AppText("Kodi connected") : AppText("Kodi unavailable"))
            HStack(spacing: 16) {
                if let milliseconds = connection.responseMilliseconds {
                    Text(String(format: AppText("Kodi response %@ ms"),
                                milliseconds.formatted(.number.precision(.fractionLength(1)))))
                }
                if let sentMbps = connection.sentMbps {
                    Text(String(format: AppText("HLS sent %@ Mbps"),
                                sentMbps.formatted(.number.precision(.fractionLength(1)))))
                }
            }
            .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func trackMenu(_ title: String, kind: String, action: String) -> some View {
        let tracks = playback.tracks.filter { $0.type == kind }
        return VStack(alignment: .leading, spacing: 4) {
            Text(AppText(title))
                .font(.caption)
                .foregroundStyle(.secondary)
            Menu {
                if kind == "sub" {
                    Button {
                        model.sendStreamControl(action, value: .string("no"))
                    } label: {
                        if tracks.contains(where: \.selected) { Text(AppText("Off")) }
                        else { Label(AppText("Off"), systemImage: "checkmark") }
                    }
                }
                ForEach(tracks) { track in
                    Button {
                        model.sendStreamControl(action, value: .integer(Int64(track.id)))
                    } label: {
                        if track.selected { Label(track.label, systemImage: "checkmark") }
                        else { Text(track.label) }
                    }
                }
                if kind == "sub" {
                    Divider()
                    Button(AppText("Open Subtitle File…")) { model.openSubtitlePanel() }
                }
            } label: {
                Text(playback.trackMenuTitle(kind: kind))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityLabel(AppText(title))
            .accessibilityValue(playback.trackMenuTitle(kind: kind))
        }
        .disabled(kind == "audio" && tracks.isEmpty)
    }

    private func time(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .hourMinuteSecond))
    }
}
