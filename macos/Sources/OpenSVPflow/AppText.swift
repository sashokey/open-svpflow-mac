import Foundation

func AppText(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: "Localizable")
}

func AppDiagnostic(_ message: String) -> String {
    let movie = "A readable local movie file is required: "
    let hooks = "mpv could not verify Lua playback hooks: "
    if message.hasPrefix(movie) {
        let path = String(message.dropFirst(movie.count))
        return String(localized: "A readable local movie file is required: \(path)", bundle: .main)
    }
    if message.hasPrefix(hooks) {
        let reason = String(message.dropFirst(hooks.count))
        return String(localized: "mpv could not verify Lua playback hooks: \(reason)", bundle: .main)
    }
    return AppText(message)
}
