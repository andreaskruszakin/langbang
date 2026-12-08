import Foundation
import OSLog

/// One local log line per interaction, so the demo shows what would be measured from day one.
/// Lines go to `Documents/events.jsonl` and to the unified log under the `events` category.
enum LearningEvent {
    case clipView(clip: String)
    case tokenTap(clip: String, word: String)
    case cardOpen(clip: String, word: String)
    case save(clip: String, word: String)
    case knowIt(clip: String, word: String)
    case returnRecognised(clip: String, word: String)
    case returnTapped(clip: String, word: String)
    case subtitleMode(String)
    case replay(clip: String), slow(clip: String), saveSentence(clip: String), share(clip: String)
    case topicsChanged([String])

    var name: String {
        switch self {
        case .clipView: "clip_view"
        case .tokenTap: "token_tap"
        case .cardOpen: "card_open"
        case .save: "save"
        case .knowIt: "i_know_this"
        case .returnRecognised: "return_recognised"
        case .returnTapped: "return_tapped"
        case .subtitleMode: "subtitle_mode"
        case .replay: "replay"
        case .slow: "slow"
        case .saveSentence: "save_sentence"
        case .share: "share"
        case .topicsChanged: "topics_changed"
        }
    }

    var fields: [String: String] {
        switch self {
        case .clipView(let clip), .replay(let clip), .slow(let clip), .saveSentence(let clip), .share(let clip):
            ["clip": clip]
        case .tokenTap(let clip, let word), .cardOpen(let clip, let word), .save(let clip, let word),
             .knowIt(let clip, let word), .returnRecognised(let clip, let word), .returnTapped(let clip, let word):
            ["clip": clip, "word": word]
        case .subtitleMode(let mode): ["mode": mode]
        case .topicsChanged(let topics): ["topics": topics.joined(separator: ",")]
        }
    }
}

@Observable
final class EventLog {
    struct Line: Identifiable, Codable {
        let id: UUID
        let at: Date
        let name: String
        let fields: [String: String]
    }

    private(set) var recent: [Line] = []
    /// Called for every event after it is written. `AppModel` uses it to count practice days and
    /// minutes from the feed's clip views without the feed knowing about progress.
    @ObservationIgnored var onLog: ((LearningEvent) -> Void)?
    private let fileURL: URL?
    private let logger = Logger(subsystem: "com.andreaskruszakin.LangBang", category: "events")
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    init(fileURL: URL? = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
        .appendingPathComponent("events.jsonl")) {
        self.fileURL = fileURL
    }

    func log(_ event: LearningEvent) {
        defer { onLog?(event) }
        let line = Line(id: UUID(), at: .now, name: event.name, fields: event.fields)
        recent.insert(line, at: 0)
        if recent.count > 50 { recent.removeLast() }
        guard let data = try? encoder.encode(line) else { return }
        logger.info("\(String(decoding: data, as: UTF8.self), privacy: .public)")
        guard let fileURL else { return }
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(data + Data("\n".utf8))
            try? handle.close()
        } else {
            try? (data + Data("\n".utf8)).write(to: fileURL)
        }
    }

    func clear() {
        recent = []
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }
}
