import Foundation

/// A word moved, for the right-answer card, the round end's hand and its Legendary showcase.
struct LevelChange: Equatable {
    let wordID: String
    let from: Int?
    let to: Int
    /// The card's status before and after. A wrong answer leaves both the same.
    var fromStatus: CardStatus = .common
    var toStatus: CardStatus = .common

    var movedUp: Bool { to > (from ?? 0) }
    /// The card turned over into its next status.
    var statusUp: Bool { toStatus > fromStatus }
    /// The card reached Legendary with this answer: the round end brings it forward.
    var reachedLegendary: Bool { statusUp && toStatus == .legendary }
}

/// How the learner's state changes as a round plays. `AppModel` calls these and saves the result;
/// the engine tests call them directly.
extension LearnerState {
    /// Count each word the learner has answered correctly, never a placement assumption.
    var recalledCount: Int { words.values.filter { $0.rightAnswers > 0 }.count }

    /// Freeze this order when dealing a round. A miss takes priority over time away.
    var reviewWords: [String] {
        let introduced = words.filter { $0.value.number != nil }
        let due = introduced.sorted { a, b in
            let left = a.value.lastHeardAt ?? a.value.metAt ?? .distantPast
            let right = b.value.lastHeardAt ?? b.value.metAt ?? .distantPast
            return left == right ? a.key < b.key : left < right
        }.map(\.key)
        return missed.filter { introduced[$0] != nil } + due.filter { !missed.contains($0) }
    }

    /// A word's level: its record, or the top level when the placement test covered it (its band or
    /// a grammar word). Nil is an unknown word.
    func level(of wordID: String, in words: [String: Word], defaultBand: Int) -> Int? {
        if let record = self.words[wordID] { return record.level }
        guard let word = words[wordID] else { return nil }
        let band = placementBand ?? defaultBand
        // The introduction teaches です itself. Afterwards use the beginner catalogue.
        if band == 0 && wordID == "desu" { return nil }
        if word.isGrammar || word.band.rawValue <= max(1, band) { return StudyRules.topLevel }
        return nil
    }

    /// A word's card status. A word with no record, a placed one included, is Common.
    func status(of wordID: String) -> CardStatus { words[wordID]?.status ?? .common }

    /// The number the next collected word gets.
    var nextNumber: Int { (words.values.compactMap(\.number).max() ?? 0) + 1 }

    /// A new-word card landed: the word starts at level 1 with the next number.
    @discardableResult
    mutating func collect(_ wordID: String, from clipID: String, at date: Date = .now) -> LevelChange {
        if let record = words[wordID] { return LevelChange(wordID: wordID, from: record.level, to: record.level) }
        words[wordID] = WordRecord(level: 1, number: nextNumber, clipID: clipID, metAt: date)
        return LevelChange(wordID: wordID, from: nil, to: 1)
    }

    /// A clip counted: its words are seen, it is watched, and it earns EXP.
    mutating func countClip(_ clip: Clip, at date: Date = .now) {
        watched.insert(clip.id)
        seenWords.formUnion(clip.wordIDs)
        for id in clip.wordIDs where words[id]?.number != nil {
            words[id]?.lastHeardAt = date
        }
        exp += Exp.clip
    }

    /// A test answer. Right moves the word up one level, its card up one status, and earns EXP.
    /// Wrong keeps the level and drops a top-level word to 2, since the placement test gave it too
    /// much credit; the card keeps its status and needs a refresh. The round passes its wrong answers
    /// to `finishRound` so they go first in line next round.
    mutating func answer(_ wordID: String, right: Bool, current: Int?, in clipID: String) -> LevelChange {
        let from = current ?? 1
        var record = words[wordID] ?? WordRecord(level: from, number: nil, clipID: clipID, metAt: .now)
        let fromStatus = record.status
        if right {
            record.level = min(StudyRules.topLevel, from + 1)
            record.rightAnswers = min(CardStatus.rightAnswersToTop, record.rightAnswers + 1)
            record.needsRefresh = false
            exp += Exp.rightAnswer
        } else {
            if from == StudyRules.topLevel { record.level = 2 }
            record.needsRefresh = true
        }
        words[wordID] = record
        return LevelChange(wordID: wordID, from: from, to: record.level, fromStatus: fromStatus,
                           toStatus: record.status)
    }

    /// The round's tests are done. The words missed in it become the next round's first tests.
    mutating func finishRound(missed thisRound: [String]) {
        missed = thisRound
        exp += Exp.round
    }

    /// "I know this word" in the dictionary.
    mutating func markKnown(_ wordID: String) {
        var record = words[wordID] ?? WordRecord(level: StudyRules.topLevel)
        record.level = StudyRules.topLevel
        words[wordID] = record
        missed.removeAll { $0 == wordID }
    }

    /// Words the learner has met: collected from a card or heard in a clip that counted.
    var metWords: Set<String> {
        seenWords.union(words.filter { $0.value.number != nil }.keys)
    }
}
