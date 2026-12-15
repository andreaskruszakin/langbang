import Foundation

/// A topic the feed can be tied to. Picked on first launch and switched from the topic chip in the top bar.
struct Topic: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    /// One kanji that stands for the topic on the picker tile.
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
    /// The token as said, in romaji: "dekimashita". Shown over the word in the subtitle line.
    let romaji: String?
    /// The meaning under the word in the subtitle line, 14 characters at most. A particle gets a tag
    /// in brackets, such as "(who)".
    let gloss: String?
    /// How the dictionary form changed here, shown on the new-word card: polite past, できる + ました.
    let form: WordForm?
    /// A short explanation specific to this occurrence, when the gloss needs context.
    let previewNote: String?

    var segments: [RubySegment] { RubySegment.parse(text) }
    var plain: String { segments.map(\.base).joined() }
    /// The token as it is read, all kana: おいしそうな.
    var reading: String { segments.map { $0.ruby ?? $0.base }.joined() }

    /// Punctuation has timestamps for line breaks but the speaker never says it.
    func isSpoken(at time: Double) -> Bool {
        word != nil && start <= time && time < end
    }
}

/// How a word changed from its dictionary form in one sentence.
struct WordForm: Codable, Hashable {
    let label: String
    let rule: String
}

/// One subtitle line of a clip: a range into `tokens` (`to` not included) and its English.
struct ClipLine: Codable, Hashable {
    let english: String
    let from: Int
    let to: Int
    /// The line taken apart for the dictionary's Grammar tab. Left out by older content.
    var grammar: LineGrammar? = nil
}

/// A line's grammar: one short summary of how the sentence is built, and the line cut into parts
/// that cover it end to end, each with a name and a note.
struct LineGrammar: Codable, Hashable {
    let summary: String
    let parts: [GrammarPart]

    /// The part that holds the token, by its index into the clip's tokens.
    func part(holding tokenIndex: Int) -> Int? {
        parts.firstIndex { $0.from <= tokenIndex && tokenIndex < $0.to }
    }
}

/// A run of a line's tokens (`to` not included) that does one job in the sentence.
struct GrammarPart: Codable, Hashable {
    let from: Int
    let to: Int
    let label: String
    let note: String
}

/// One clip in the feed: a real person saying one to three lines, a few seconds long.
struct Clip: Codable, Identifiable, Hashable {
    let id: String
    let topic: String
    let english: String
    /// The word v0 taught in this clip. The study flow works out new words from the learner's
    /// levels instead; onboarding's try-it step still uses it.
    let newWord: String?
    let duration: Double
    let video: String
    let glyph: String
    let voice: String
    let tokens: [Token]
    /// The mp4's pixel size. Left out by older content, which was all portrait.
    let width: Int?
    let height: Int?
    /// Left out when the clip is one line.
    let lines: [ClipLine]?

    var plainSentence: String { tokens.map(\.plain).joined() }

    /// Landscape clips sit at 16:9 in the upper middle; portrait ones fill the screen.
    var isLandscape: Bool { (width ?? 0) > (height ?? 1) }

    /// The clip's lines, with a single line covering every token when the content gives none.
    var sentenceLines: [ClipLine] {
        guard let lines, !lines.isEmpty else { return [ClipLine(english: english, from: 0, to: tokens.count)] }
        return lines
    }

    /// The line a token belongs to.
    func line(of tokenIndex: Int) -> ClipLine? {
        sentenceLines.first { $0.from <= tokenIndex && tokenIndex < $0.to }
    }

    /// Every distinct word id in the clip, in the order they are said.
    var wordIDs: [String] {
        var seen = Set<String>()
        return tokens.compactMap(\.word).filter { seen.insert($0).inserted }
    }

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

    /// The shorter form for the dictionary's fact list: "Top 1,000".
    var short: String { self == .rare ? "Rare" : String(label.dropLast(5)) }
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
    /// A short English label for under the word in the feed: "salt rice ball". Particles have none.
    let gloss: String?
    /// One plain Japanese sentence, for the dictionary's 日本語 tab.
    let definitionJa: String?
    /// One entry per kanji in the lemma; empty for a kana word.
    let kanji: [KanjiEntry]?
    /// One or two sentences on how the word behaves, for the Grammar tab.
    let grammar: String?
    /// The kind of word on its card, a `CardKind` raw value. Left out by older content; `CardKind`
    /// then works it out from `pos`. Kept as a string so a kind this build doesn't know still loads.
    let cardKind: String?
    /// The word's own drawing, an icon name without its prefix such as `w_oishii`. Left out when the
    /// word shows its kind's drawing.
    let art: String?
    /// Where the pitch falls, from Kanjium. Left out for words Kanjium doesn't list.
    let pitch: PitchAccent?

    /// The kind of word without its detail: "verb (godan)" and "noun, suru verb" give "verb" and "noun".
    /// A proper noun reads "name", the word a learner uses for Tokyo or Sonic.
    var kind: String {
        if isName { return "name" }
        let head = pos.split(separator: ",").first.map(String.init) ?? pos
        return (head.split(separator: "(").first.map(String.init) ?? head).trimmingCharacters(in: .whitespaces)
    }

    /// Particles, the copula and auxiliaries are grammar, not vocabulary: they start known and are
    /// never tested.
    var isGrammar: Bool { ["particle", "copula", "auxiliary"].contains(where: pos.contains) }

    /// Names are never tested either; "What does Tokyo mean?" asks nothing.
    var isName: Bool { pos.contains("name") || pos.contains("proper") }

    /// A noun, verb or adjective, the kind of word a round opens on. Pronouns and names are not.
    var isContentWord: Bool {
        guard !pos.hasPrefix("pronoun"), !pos.hasPrefix("proper noun") else { return false }
        return ["noun", "verb", "i-adjective", "na-adjective"].contains(where: pos.hasPrefix)
    }

    /// The meaning a test asks for and a card shows: the feed label, else the first sense cut at its
    /// first comma or bracket.
    var shortMeaning: String {
        if let gloss, !gloss.isEmpty { return gloss }
        let first = meanings.first ?? ""
        let cut = first.split(separator: "(").first?.split(separator: ",").first ?? ""
        return cut.trimmingCharacters(in: .whitespaces)
    }

    /// In a self-introduction こと links a nickname to a name.
    func cardMeaning(in token: Token?) -> String {
        if token?.gloss == "(a.k.a.)" { return "also known as" }
        if id == "desu" { return "am, is, are" }
        return shortMeaning
    }

    /// The lemma as it is written, without the furigana markup: 美味しい.
    var written: String { RubySegment.parse(lemma).map(\.base).joined() }
    /// The lemma as it is read, all kana: おいしい.
    var reading: String { RubySegment.parse(lemma).map { $0.ruby ?? $0.base }.joined() }
}

/// A word's pitch accent in standard Tokyo Japanese: the word cut into morae, and `drop`, the
/// mora after which the pitch falls. 0 means it never falls, so a particle after it stays high.
struct PitchAccent: Codable, Hashable {
    let morae: [String]
    let drop: Int

    /// High or low for each mora, then one more for a particle said after the word, which is how a
    /// word that falls on its last mora tells itself apart from one that never falls. The first mora
    /// is low unless the fall comes right after it.
    var highs: [Bool] {
        (0...morae.count).map { index in
            if drop == 1 { return index == 0 }
            if index == 0 { return false }
            return drop == 0 || index < drop
        }
    }
}

/// One kanji of a lemma, for the dictionary's Kanji tab. Everything past the readings comes from
/// KANJIDIC2, KRADFILE, JMdict and KanjiVG, and is left out where those have nothing.
struct KanjiEntry: Codable, Hashable {
    let char: String
    let meaning: String
    let on: [String]
    let kun: [String]
    let strokes: Int?
    let radical: Radical?
    /// Rank among the 2,500 kanji newspapers use most, 1 the commonest. nil for a rarer kanji.
    let frequency: Int?
    /// Common words written with this kanji.
    let examples: [KanjiExample]?
    /// Kanji that hold this one as a part.
    let partOf: [String]?
    /// KanjiVG's strokes in the order they are written, as SVG path data on a 109 by 109 box.
    let strokePaths: [String]?

    struct Radical: Codable, Hashable {
        let char: String
        let meaning: String
    }

    struct KanjiExample: Codable, Hashable {
        let word: String
        let reading: String
        let meaning: String
    }
}

/// `study.json`: what the placement test asks, commonest word first.
struct StudyConfig: Codable {
    struct Placement: Codable {
        let questions: [String]
        let defaultResult: Int
    }
    let placement: Placement

    /// Used when `study.json` is not in the bundle yet, with the same default result the plan gives it.
    static let fallback = StudyConfig(placement: Placement(questions: [], defaultResult: 2))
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
