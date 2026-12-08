import Foundation

/// A topic the feed can be tied to. Picked on first launch and switched from the top chip or the rail.
struct Topic: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    /// One kanji that stands for the topic on the rail avatar and the picker tile.
    let glyph: String
    let kana: String
}

/// How a token sits in its sentence, drawn by the sentence-shape strip on the word card.
enum SentenceRole: String, Codable {
    case topic, subject, object, place, time, verb, other

    var label: String {
        switch self {
        case .topic: "Topic"
        case .subject: "Who"
        case .object: "What"
        case .place: "Where"
        case .time: "When"
        case .verb: "Ends on"
        case .other: "How"
        }
    }
}

/// One timed piece of a spoken sentence. `text` carries furigana markup: `{本当|ほんとう}に`.
struct Token: Codable, Hashable {
    let text: String
    let start: Double
    let end: Double
    /// Dictionary id. Punctuation has none and can't be tapped.
    let word: String?
    let role: SentenceRole?
    /// What the word means in this sentence, when it differs from the dictionary's first sense.
    let meaningHere: String?

    var segments: [RubySegment] { RubySegment.parse(text) }
    var plain: String { segments.map(\.base).joined() }
}

/// One clip in the feed: a single spoken sentence, 3 to 5 seconds, with its own new word.
struct Clip: Codable, Identifiable, Hashable {
    let id: String
    let topic: String
    let english: String
    /// The word this clip teaches. The feed marks it so the eye lands there.
    let newWord: String
    let duration: Double
    let video: String
    let glyph: String
    let voice: String
    /// Set on clips cut from real recordings of people talking, as opposed to a voiced sample.
    let realPerson: Bool?
    let tokens: [Token]

    var isRealPerson: Bool { realPerson == true }

    var plainSentence: String { tokens.map(\.plain).joined() }

    func tokenIndex(of wordID: String) -> Int? { tokens.firstIndex { $0.word == wordID } }
    func contains(_ wordID: String) -> Bool { tokens.contains { $0.word == wordID } }
}

/// Frequency band, estimated by hand for the sample words.
enum FrequencyBand: Int, Codable {
    case top1k = 1, top2k, top5k, top10k, top20k, rare

    var label: String {
        switch self {
        case .top1k: "Top 1,000 word"
        case .top2k: "Top 2,000 word"
        case .top5k: "Top 5,000 word"
        case .top10k: "Top 10,000 word"
        case .top20k: "Top 20,000 word"
        case .rare: "Rare word"
        }
    }

    /// Filled bars out of five on the card, more bars for more common words.
    var bars: Int { max(1, 6 - rawValue) }
}

struct ExampleSentence: Codable, Hashable {
    let jp: String
    let en: String
}

/// A dictionary entry. Written by hand for v0; JMdict replaces it later.
struct Word: Codable, Identifiable, Hashable {
    let id: String
    let lemma: String
    let romaji: String
    let meanings: [String]
    let pos: String
    let band: FrequencyBand
    let example: ExampleSentence?

    /// The lemma as it is written, without the furigana markup: 美味しい.
    var written: String { RubySegment.parse(lemma).map(\.base).joined() }
    /// The lemma as it is read, all kana: おいしい.
    var reading: String { RubySegment.parse(lemma).map { $0.ruby ?? $0.base }.joined() }
}

/// A piece of text with optional furigana over it.
struct RubySegment: Hashable {
    let base: String
    let ruby: String?

    /// Parses `{漢字|かんじ}` markup into segments; text outside braces has no ruby.
    static func parse(_ markup: String) -> [RubySegment] {
        var result: [RubySegment] = []
        var plain = ""
        var rest = Substring(markup)
        while let open = rest.firstIndex(of: "{") {
            plain += rest[..<open]
            guard let bar = rest[open...].firstIndex(of: "|"),
                  let close = rest[bar...].firstIndex(of: "}") else { break }
            if !plain.isEmpty { result.append(RubySegment(base: plain, ruby: nil)); plain = "" }
            result.append(RubySegment(base: String(rest[rest.index(after: open)..<bar]),
                                      ruby: String(rest[rest.index(after: bar)..<close])))
            rest = rest[rest.index(after: close)...]
        }
        plain += rest
        if !plain.isEmpty { result.append(RubySegment(base: plain, ruby: nil)) }
        return result
    }
}
