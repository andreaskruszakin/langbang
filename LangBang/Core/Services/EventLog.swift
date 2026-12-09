import Foundation
import OSLog

/// One local log line per interaction, so the demo shows what would be measured from day one.
/// Lines go to `Documents/events.jsonl` and to the unified log under the `events` category.
enum LearningEvent {
    case clipView(clip: String)
    case clipCounted(clip: String)
    case tooFast(clip: String)
    case collect(clip: String, word: String)
    case answer(clip: String, word: String, right: Bool)
    case roundEnd(missed: Int)
    case tokenTap(clip: String, word: String)
    case knowIt(clip: String, word: String)
    case placement(band: Int)
    case subtitleMode(String)
    case handsFree(Bool)
    case replay(clip: String), slow(clip: String), share(clip: String), banger(clip: String)
    case report(clip: String, reason: String)
    case topicsChanged([String])

    var name: String {
        switch self {
        case .clipView: "clip_view"
        case .clipCounted: "clip_counted"
        case .tooFast: "too_fast"
        case .collect: "collect"
        case .answer: "answer"
        case .roundEnd: "round_end"
        case .tokenTap: "token_tap"
        case .knowIt: "i_know_this"
        case .placement: "placement"
        case .subtitleMode: "subtitle_mode"
        case .handsFree: "hands_free"
        case .replay: "replay"
        case .slow: "slow"
        case .share: "share"
        case .banger: "banger"
        case .report: "report"
        case .topicsChanged: "topics_changed"
        }
    }

    var fields: [String: String] {
        switch self {
        case .clipView(let clip), .clipCounted(let clip), .tooFast(let clip), .replay(let clip), .slow(let clip),
             .share(let clip), .banger(let clip):
            ["clip": clip]
        case .collect(let clip, let word), .tokenTap(let clip, let word), .knowIt(let clip, let word):
            ["clip": clip, "word": word]
        case .answer(let clip, let word, let right): ["clip": clip, "word": word, "right": String(right)]
        case .roundEnd(let missed): ["missed": String(missed)]
        case .placement(let band): ["band": String(band)]
        case .subtitleMode(let mode): ["mode": mode]
        case .handsFree(let on): ["on": String(on)]
        case .report(let clip, let reason): ["clip": clip, "reason": reason]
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
