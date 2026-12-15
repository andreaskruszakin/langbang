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

    /// Up to ten clips with no unknown word, once the opening clip's words have their cards.
    /// Clips that hold the round's new words come first, then clips holding words being learned
    /// (lowest level first), then clips never watched, then clip order. Never the opening clip again.
    func followers(newWords: [String], excluding: Set<String>, watched: Set<String>) -> [Clip] {
        let fresh = Set(newWords)
        func learning(_ clip: Clip) -> Int {
            clip.wordIDs.compactMap(levels).filter { $0 < StudyRules.topLevel }.min() ?? StudyRules.topLevel
        }
        let ranked = clips.enumerated().filter { _, clip in
            !excluding.contains(clip.id) && unknownWords(in: clip).isEmpty
        }.map { offset, clip in
            (clip: clip, key: [clip.wordIDs.contains(where: fresh.contains) ? 0 : 1, learning(clip),
                               watched.contains(clip.id) ? 1 : 0, offset])
        }
        return ranked.sorted { $0.key.lexicographicallyPrecedes($1.key) }
            .prefix(StudyRules.clipsPerRound).map(\.clip)
    }

    /// Plans a round. The followers are picked as if the new words already had their cards (level 1),
    /// since a clip holding the round's new word only stops having unknown words once it has one.
    static func plan(clips: [Clip], words: [String: Word], levels: @escaping (String) -> Int?,
                     watched: Set<String>) -> RoundPlan {
        // Alternate names and short phrases so the first round covers five meanings
        // even if the learner chose a topic with no introductory clips.
        if words["desu"] != nil, levels("desu") == nil {
            let starters = clips.filter { $0.newWord == "desu" && $0.contains("desu") }
                .sorted { $0.id.compare($1.id, options: .numeric) == .orderedAscending }
            let groups = Dictionary(grouping: starters) { clip in
                clip.wordIDs.allSatisfy { $0 == "desu" || words[$0]?.isName == true }
            }
            let names = groups[true] ?? [], phrases = groups[false] ?? []
            let order = (0..<max(names.count, phrases.count)).flatMap { index in
                [names, phrases].compactMap { $0.indices.contains(index) ? $0[index] : nil }
            }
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
                                        watched: watched)
        return RoundPlan(opening: opening, newWords: newWords, clips: followers)
    }

    /// Five tests from the clips that counted this round. Words in this order: the round's new
    /// words, words answered wrong last round, words being learned (lowest level first), then
    /// top-level words. No word twice; grammar words and names are never tested.
    func tests<G: RandomNumberGenerator>(newWords: [String], missed: [String], counted: [Clip],
                                         using generator: inout G) -> [TestQuestion] {
        var whereSaid: [String: (clip: Clip, token: Int)] = [:]
        var order: [String] = []
        for clip in counted {
            for (index, token) in clip.tokens.enumerated() {
                // Only the starter lesson explicitly teaches a grammar word.
                guard let id = token.word, let word = words[id], !word.isName,
                      !word.isGrammar || (id == "desu" && (newWords.contains(id) || missed.contains(id))),
                      !word.shortMeaning.isEmpty, whereSaid[id] == nil else { continue }
                whereSaid[id] = (clip, index)
                order.append(id)
            }
        }
        let learning = order.filter { (levels($0) ?? 0) < StudyRules.topLevel }
            .enumerated().sorted { a, b in
                let la = levels(a.element) ?? 0, lb = levels(b.element) ?? 0
                return la != lb ? la < lb : a.offset < b.offset
            }.map(\.element)
        let top = order.filter { levels($0) == StudyRules.topLevel }
        var picked: [String] = []
        for id in newWords + missed + learning + top where whereSaid[id] != nil && !picked.contains(id) {
            picked.append(id)
            if picked.count == StudyRules.testsPerRound { break }
        }
        return picked.compactMap { id in
            guard let place = whereSaid[id], let word = words[id] else { return nil }
            let wrong = distractors(for: word, using: &generator)
            guard wrong.count == 3 else { return nil }
            let meaning = word.cardMeaning(in: place.clip.tokens[place.token])
            let choices = ([meaning] + wrong).shuffled(using: &generator)
            return TestQuestion(clip: place.clip, tokenIndex: place.token, wordID: id, choices: choices,
                                answer: choices.firstIndex(of: meaning) ?? 0)
        }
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
