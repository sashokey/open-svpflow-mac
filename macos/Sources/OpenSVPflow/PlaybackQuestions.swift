struct PlaybackQuestions {
    struct Question {
        let id: String
        let files: [String]
        let stale: Bool
    }

    private(set) var pending: Question?
    private var handled = Set<String>()

    mutating func offer(id: String, files: [String], stale: Bool) {
        guard pending == nil, !handled.contains(id), !files.isEmpty else { return }
        pending = Question(id: id, files: files, stale: stale)
    }

    mutating func finish(_ id: String) {
        handled.insert(id)
        pending = nil
    }

    mutating func automaticCancellation() -> Question? {
        guard let pending else { return nil }
        if pending.stale {
            finish(pending.id)
            return nil
        }
        return pending
    }
}
