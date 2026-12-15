import Foundation

/// The study flow's rules, from `Docs/langbang/exercise-v1/PLAN.md`, "How the study flow works".
/// Pure functions over the catalogue and the learner's levels, so they run in `swift test` without
/// the app. The feed asks them what to play; `LearnerState`'s study methods record what happened.
enum StudyRules {
    /// Clips in a round after the opening clip.
    static let clipsPerRound = 10
    /// Tests at the end of a round.
    static let testsPerRound = 5
    /// The top level. A word at this level is known.
    static let topLevel = 4
    /// A clip counts when the learner stayed for this share of its length.
    static let countShare = 0.8
    /// Seconds a new-word card and the round end wait before moving on.
    static let countdown: Double = 5
    /// Seconds a test waits after the answer before the next one.
    static let afterAnswer: Double = 1.5
    /// A round opens on a new word that at least this many later clips say, when one exists.
    static let comesBack = 4

    /// The learner stayed long enough on a clip for it to count.
    static func counts(stayed seconds: Double, duration: Double) -> Bool {
        seconds >= duration * countShare
    }
}

/// EXP and the learner's level. Placeholder numbers from the plan, kept in one table so tuning them
/// is one edit.
enum Exp {
    static let clip = 10
    static let rightAnswer = 20
    static let round = 50

    /// EXP in total that reaches level `n`: 100, 300, 600, 1000.
    static func threshold(_ n: Int) -> Int { 100 * n * (n + 1) / 2 }

    /// The level a total reaches, starting at 0.
    static func level(for total: Int) -> Int {
        var n = 0
        while threshold(n + 1) <= total { n += 1 }
        return n
    }

    /// How far the total is from this level to the next, 0 to 1. Drives the ring in the top bar.
    static func progress(for total: Int) -> Double {
        let n = level(for: total)
        let from = n == 0 ? 0 : threshold(n), to = threshold(n + 1)
        return Double(total - from) / Double(to - from)
    }
}

/// What a round plays before its tests: the clip that opens it, the words its cards introduce,
/// and the clips with no unknown word that follow.
struct RoundPlan: Equatable {
    let opening: Clip?
    /// Unknown words in the opening clip, in the order they are said. One card each.
    let newWords: [String]
    let clips: [Clip]

    /// A replay, a requeued page and a second mention in one sentence share the clip's ID.
    func examples(of word: String, in counted: [Clip]) -> Int {
        Set(counted.filter { $0.contains(word) }.map(\.id)).count
    }
}

/// One test: replay `clip`, then ask what the word at `tokenIndex` means.
struct TestQuestion: Equatable, Identifiable {
    var id: String { wordID }
    let clip: Clip
    let tokenIndex: Int
    let wordID: String
    /// Four meanings, shuffled.
    let choices: [String]
    let answer: Int
}

/// Plans rounds and tests. `levels` gives a word's level, nil for an unknown word, so the rules
/// read the learner without depending on how the state stores it.
struct RoundPlanner {
    /// Clips in clip order: the learner's topics first, as the feed always ordered them.
    let clips: [Clip]
    let words: [String: Word]
    let levels: (String) -> Int?

    func unknownWords(in clip: Clip) -> [String] {
        clip.wordIDs.filter { words[$0] != nil && levels($0) == nil }
    }

    /// The opening rule in content.md, "How a round picks its new word". Among unwatched clips with
    /// exactly one unknown word, where that word is a noun, verb or adjective, count the other such
    /// clips whose only unknown word is the same one: the clips it opens up once learned. Open on the
    /// clip with the highest count, at least `StudyRules.comesBack`; ties go to the commoner word, the
    /// shorter clip, then clip order. With none, the commonest single unknown word, then clip order;
    /// else the clip with the fewest unknown words. Without any unknown word, no card.
    /// `scripts/content/check_rounds.py` plays the same rule on the bundle.
    func opening(watched: Set<String>) -> Clip? {
        let candidates = clips.enumerated().compactMap { offset, clip -> (offset: Int, clip: Clip, unknown: [String])? in
            guard !watched.contains(clip.id) else { return nil }
            let unknown = unknownWords(in: clip)
            return unknown.isEmpty ? nil : (offset, clip, unknown)
        }
        let single = candidates.filter { $0.unknown.count == 1 }
        func band(_ id: String) -> Int { words[id]?.band.rawValue ?? Int.max }
        let opensUp = single.compactMap { candidate -> (key: [Int], clip: Clip)? in
            let word = candidate.unknown[0]
            guard words[word]?.isContentWord == true else { return nil }
            let count = single.filter { $0.clip.id != candidate.clip.id && $0.unknown[0] == word }.count
            guard count >= StudyRules.comesBack else { return nil }
            let size = candidate.clip.tokens.filter { $0.word != nil }.count
            return ([-count, band(word), size, candidate.offset], candidate.clip)
        }
        if let best = opensUp.min(by: { $0.key.lexicographicallyPrecedes($1.key) }) { return best.clip }
        if !single.isEmpty {
            return single.min { a, b in
                let bandA = band(a.unknown[0]), bandB = band(b.unknown[0])
                return bandA != bandB ? bandA < bandB : a.offset < b.offset
            }?.clip
        }
        return candidates.min { a, b in
            a.unknown.count != b.unknown.count ? a.unknown.count < b.unknown.count : a.offset < b.offset
        }?.clip
    }

    /// Some endings share the dictionary entry for です but don't say the form on its card.
    private func matches(_ token: Token, _ id: String) -> Bool {
        token.word == id && (id != "desu" || token.plain == words[id]?.written)
    }

    /// Prefer a short line that says just the two words in their plain forms. Use the same
    /// choice for the first follow-up and for the returning word's question if it counted.
    func bridge(in pool: [Clip], newWords: [String], reviewWords: [String]) -> (clip: Clip, word: String)? {
        for id in reviewWords where !newWords.contains(id) {
            let pairs = pool.compactMap { clip -> (clip: Clip, key: [Int])? in
                guard let old = clip.tokens.first(where: { matches($0, id) }),
                      let new = clip.tokens.first(where: { $0.word.map(newWords.contains) == true }) else { return nil }
                let size = clip.tokens.filter { $0.word != nil }.count
                return (clip, [old.form == nil && new.form == nil ? 0 : 1, size])
            }
            if let best = pairs.min(by: { $0.key.lexicographicallyPrecedes($1.key) }) {
                return (best.clip, id)
            }
        }
        return nil
    }

    private static func alternate(_ a: [Clip], _ b: [Clip]) -> [Clip] {
        (0..<max(a.count, b.count)).flatMap { index in
            [a, b].compactMap { $0.indices.contains(index) ? $0[index] : nil }
        }
    }

    /// Alternate examples of the new word with review. Either group can fill gaps in the
    /// other. Reuse watched clips only when there aren't ten different unwatched choices.
    func followers(newWords: [String], excluding: Set<String>, watched: Set<String>,
                   reviewWords: [String] = []) -> [Clip] {
        var seen = excluding
        let pool = clips.filter { seen.insert($0.id).inserted && unknownWords(in: $0).isEmpty }
        func reinforces(_ clip: Clip) -> Bool { newWords.contains(where: clip.contains) }
        let examples = pool.filter(reinforces)
        let reviews = pool.filter { !reinforces($0) }.map { clip in
            let priority = reviewWords.firstIndex { id in clip.tokens.contains { matches($0, id) } }
            let level = clip.wordIDs.compactMap(levels).min() ?? StudyRules.topLevel
            let vocabulary = clip.wordIDs.contains { words[$0]?.isName == false && words[$0]?.isGrammar == false }
            let size = clip.tokens.filter { $0.word != nil }.count
            return (clip: clip, key: [priority ?? Int.max, level, vocabulary ? 0 : 1, size])
        }.sorted { $0.key.lexicographicallyPrecedes($1.key) }.map(\.clip)
        func ordered(wasWatched: Bool) -> [Clip] {
            var selected = examples.filter { watched.contains($0.id) == wasWatched }
            if let pair = bridge(in: selected, newWords: newWords, reviewWords: reviewWords) {
                selected.removeAll { $0.id == pair.clip.id }
                selected.insert(pair.clip, at: 0)
            }
            return Self.alternate(selected, reviews.filter { watched.contains($0.id) == wasWatched })
        }
        var order = ordered(wasWatched: false)
        if order.count < StudyRules.clipsPerRound { order += ordered(wasWatched: true) }
        return Array(order.prefix(StudyRules.clipsPerRound))
    }

    /// Plans a round. The followers are picked as if the new words already had their cards (level 1),
    /// since a clip holding the round's new word only stops having unknown words once it has one.
    static func plan(clips: [Clip], words: [String: Word], levels: @escaping (String) -> Int?,
                     watched: Set<String>, reviewWords: [String] = []) -> RoundPlan {
        // Alternate names and short phrases so the first round covers five meanings
        // even if the learner chose a topic with no introductory clips.
        if words["desu"] != nil, levels("desu") == nil {
            let starters = clips.filter { $0.newWord == "desu" && $0.contains("desu") }
                .sorted { $0.id.compare($1.id, options: .numeric) == .orderedAscending }
            let groups = Dictionary(grouping: starters) { clip in
                clip.wordIDs.allSatisfy { $0 == "desu" || words[$0]?.isName == true }
            }
            let names = groups[true] ?? [], phrases = groups[false] ?? []
            let order = alternate(names, phrases)
            if let first = order.first, order.count > StudyRules.clipsPerRound {
                return RoundPlan(opening: first, newWords: ["desu"],
                                 clips: Array(order.dropFirst().prefix(StudyRules.clipsPerRound)))
            }
        }
        let before = RoundPlanner(clips: clips, words: words, levels: levels)
        let opening = before.opening(watched: watched)
        let newWords = opening.map(before.unknownWords) ?? []
        let after = RoundPlanner(clips: clips, words: words) { newWords.contains($0) ? 1 : levels($0) }
        let followers = after.followers(newWords: newWords, excluding: Set([opening?.id].compactMap { $0 }),
                                        watched: watched, reviewWords: reviewWords)
        return RoundPlan(opening: opening, newWords: newWords, clips: followers)
    }

    /// Test new, missed and returning words first, then fill by level from counted clips.
    func tests<G: RandomNumberGenerator>(newWords: [String], missed: [String], counted: [Clip],
                                         reviewWords: [String] = [], using generator: inout G) -> [TestQuestion] {
        let priority = newWords + missed + reviewWords
        var whereSaid: [String: [(clip: Clip, token: Int)]] = [:]
        var order: [String] = []
        for clip in counted {
            for (index, token) in clip.tokens.enumerated() {
                // Only the starter lesson explicitly teaches a grammar word.
                guard let id = token.word, let word = words[id], !word.isName,
                      !word.isGrammar || (id == "desu" && priority.contains(id) && matches(token, id)),
                      !word.shortMeaning.isEmpty else { continue }
                if whereSaid[id] == nil { order.append(id) }
                whereSaid[id, default: []].append((clip, index))
            }
        }
        let byLevel = order.sorted { (levels($0) ?? 0) < (levels($1) ?? 0) }
        let pair = bridge(in: counted, newWords: newWords, reviewWords: reviewWords)
        var questions: [TestQuestion] = []
        var used = Set<String>()
        // Keep the priority words even in a short deck. For the rest, exhaust unused clips first.
        for (ids, allowReuse) in [(priority, true), (byLevel, false), (byLevel, true)] {
            for id in ids where !questions.contains(where: { $0.wordID == id }) {
                guard let places = whereSaid[id], let word = words[id] else { continue }
                let unused = places.filter { !used.contains($0.clip.id) }
                let preferred = unused.first {
                    id == pair?.word ? $0.clip.id == pair?.clip.id : $0.clip.id != pair?.clip.id
                }
                guard let place = preferred ?? unused.first ?? (allowReuse ? places.first : nil) else { continue }
                let wrong = distractors(for: word, using: &generator)
                guard wrong.count == 3 else { continue }
                used.insert(place.clip.id)
                let meaning = word.cardMeaning(in: place.clip.tokens[place.token])
                let choices = ([meaning] + wrong).shuffled(using: &generator)
                questions.append(TestQuestion(clip: place.clip, tokenIndex: place.token, wordID: id,
                                              choices: choices, answer: choices.firstIndex(of: meaning) ?? 0))
                if questions.count == StudyRules.testsPerRound { return questions }
            }
        }
        return questions
    }

    /// Three meanings of other words of the same kind, falling back to any word, never one that reads
    /// the same as the right meaning and never two the same.
    func distractors<G: RandomNumberGenerator>(for word: Word, using generator: inout G) -> [String] {
        func same(_ a: String, _ b: String) -> Bool {
            a.trimmingCharacters(in: .whitespaces).lowercased() == b.trimmingCharacters(in: .whitespaces).lowercased()
        }
        let pool = words.values.filter { $0.id != word.id && !$0.isGrammar && !$0.isName && !$0.shortMeaning.isEmpty }
            .sorted { $0.id < $1.id }
        var picked: [String] = []
        for group in [pool.filter { $0.kind == word.kind }.shuffled(using: &generator),
                      pool.filter { $0.kind != word.kind }.shuffled(using: &generator)] {
            for other in group where picked.count < 3 {
                let meaning = other.shortMeaning
                if same(meaning, word.shortMeaning) || picked.contains(where: { same($0, meaning) }) { continue }
                picked.append(meaning)
            }
        }
        return picked
    }
}

/// A seeded generator, so tests and screenshots get the same answers in the same places.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
