import Foundation

/// Persists the learner's state as one JSON file in Application Support.
/// v0 keeps everything on the device: no account, no backend, nothing leaves the phone.
struct LocalStore {
    let fileURL: URL

    static let standard = LocalStore(fileURL: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("learner.json"))

    func load() -> LearnerState {
        guard let data = try? Data(contentsOf: fileURL),
              let state = try? JSONDecoder.iso.decode(LearnerState.self, from: data) else { return LearnerState() }
        return state
    }

    func save(_ state: LearnerState) {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder.iso.encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func reset() { try? FileManager.default.removeItem(at: fileURL) }
}

private extension JSONDecoder {
    static let iso: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

private extension JSONEncoder {
    static let iso: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}
