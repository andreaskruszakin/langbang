import Foundation
import XCTest
@testable import StudyEngine

/// The rules in PLAN.md's "How the study flow works", checked on a small catalogue of eight clips
/// (`Fixtures/`). With study.json's default result of 2, words in bands 1 and 2 start known, so the
/// fixtures put sushi and 一緒に in band 2 only where a test raises the placement band itself.
final class StudyRoundTests: XCTestCase {
    struct Catalogue {
        let clips: [Clip]
        let words: [String: Word]
    }

    private struct ClipFile: Decodable { let clips: [Clip] }

    static func load(clips clipsURL: URL, words wordsURL: URL) throws -> Catalogue {
        let clips = try JSONDecoder().decode(ClipFile.self, from: Data(contentsOf: clipsURL)).clips
        let words = try JSONDecoder().decode([Word].self, from: Data(contentsOf: wordsURL))
        return Catalogue(clips: clips, words: Dictionary(uniqueKeysWithValues: words.map { ($0.id, $0) }))
    }

    private var catalogue: Catalogue!

    override func setUpWithError() throws {
        let fixtures = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        catalogue = try Self.load(clips: fixtures.appendingPathComponent("clips.json"),
                                  words: fixtures.appendingPathComponent("words.json"))
    }

    /// A learner who placed at band 1: only the commonest words and grammar start known.
    private func learner(_ edit: (inout LearnerState) -> Void = { _ in }) -> LearnerState {
        var state = LearnerState()
        state.placementBand = 1
        edit(&state)
        return state
    }

    private func planner(_ state: LearnerState) -> RoundPlanner {
        RoundPlanner(clips: catalogue.clips, words: catalogue.words) {
            state.level(of: $0, in: self.catalogue.words, defaultBand: 2)
        }
    }

    private func plan(_ state: LearnerState) -> RoundPlan {
        RoundPlanner.plan(clips: catalogue.clips, words: catalogue.words,
                          levels: { state.level(of: $0, in: self.catalogue.words, defaultBand: 2) },
                          watched: state.watched)
    }

    // MARK: The opening clip

    func testOpeningTakesTheClipWithOneUnknownWordAndTheCommonestWord() {
        // c1 (ramen, band 3), c2 (sushi, band 2) and c6 (karaage, band 3) each hold one unknown word.
        let round = plan(learner())
        XCTAssertEqual(round.opening?.id, "c2")
        XCTAssertEqual(round.newWords, ["sushi"])
    }

    func testOpeningTiesGoToClipOrder() {
        // Sushi known: c1 (ramen), c4 (umai) and c6 (karaage) are all band 3.
        let round = plan(learner { $0.markKnown("sushi") })
        XCTAssertEqual(round.opening?.id, "c1")
    }

    func testOpeningSkipsWatchedClips() {
        // c2 watched: sushi is still unknown, and c8 holds it alone, so c8 (band 2) beats c1 (band 3).
        let round = plan(learner { $0.watched = ["c2"] })
        XCTAssertEqual(round.opening?.id, "c8")
    }

    func testOpeningFallsBackToTheFewestUnknownWords() {
        // Every clip with one unknown word watched; c4 holds two (sushi and umai).
        let round = plan(learner { $0.watched = ["c1", "c2", "c6", "c8"] })
        XCTAssertEqual(round.opening?.id, "c4")
        XCTAssertEqual(round.newWords, ["sushi", "umai"])
    }

    func testRoundOpensWithoutACardWhenNoClipHasAnUnknownWord() {
        let round = plan(learner { $0.placementBand = 6 })
        XCTAssertNil(round.opening)
        XCTAssertTrue(round.newWords.isEmpty)
        XCTAssertFalse(round.clips.isEmpty)
    }

    // MARK: The clips after it

    func testFollowersHoldNoUnknownWordAndComeInTheStatedOrder() {
        let state = learner {
            // ご飯 is being learned, and c3 was already watched.
            $0.words["gohan"] = WordRecord(level: 2)
            $0.watched = ["c3"]
        }
        let round = plan(state)
        // c8 holds the new word; c7 holds ご飯 at level 2. The watched c3 fills the last gap.
        XCTAssertEqual(round.clips.map(\.id), ["c8", "c7", "c5", "c3"])
        let levels = planner(state)
        for clip in round.clips where clip.id != "c8" {
            XCTAssertTrue(levels.unknownWords(in: clip).isEmpty, clip.id)
        }
        XCTAssertFalse(round.clips.contains { $0.id == round.opening?.id })
    }

    func testRoundIsShorterWhenContentRunsOut() {
        let round = plan(learner())
        XCTAssertLessThan(round.clips.count, StudyRules.clipsPerRound)
        XCTAssertEqual(Set(round.clips.map(\.id)).count, round.clips.count, "a clip twice in one round")
    }

    func testReviewsFollowTheSuppliedPriorityEvenForKnownWords() {
        let planner = planner(learner { $0.words["gohan"] = WordRecord(level: 2) })
        let clips = planner.followers(newWords: [], excluding: [], watched: [], reviewWords: ["mizu", "gohan"])
        XCTAssertEqual(clips.map(\.id), ["c5", "c3", "c7"])
    }

    // MARK: Tests

    func testFiveTestsNoWordTwiceNewWordFirst() {
        var state = learner { $0.missed = ["gohan"] }
        let round = plan(state)
        state.collect("sushi", from: "c2")
        var generator = SeededGenerator(seed: 7)
        let tests = planner(state).tests(newWords: round.newWords, missed: state.missed,
                                         counted: [round.opening!] + round.clips, using: &generator)
        XCTAssertEqual(tests.count, StudyRules.testsPerRound)
        XCTAssertEqual(tests.first?.wordID, "sushi")
        XCTAssertEqual(tests.dropFirst().first?.wordID, "gohan", "last round's miss comes second")
        XCTAssertEqual(Set(tests.map(\.wordID)).count, tests.count, "a word tested twice")
        for test in tests {
            let word = catalogue.words[test.wordID]!
            XCTAssertFalse(word.isGrammar || word.isName, test.wordID)
            XCTAssertEqual(test.clip.tokens[test.tokenIndex].word, test.wordID)
            XCTAssertEqual(test.choices.count, 4)
            XCTAssertEqual(test.choices[test.answer], word.shortMeaning)
        }
    }

    func testWrongAnswersNeverMatchTheRightMeaning() {
        // 美味しい and うまい both mean "tasty"; the other must never be offered as a wrong answer.
        let planner = planner(learner())
        for seed in 0..<200 {
            var generator = SeededGenerator(seed: UInt64(seed))
            for id in ["oishii", "umai"] {
                let wrong = planner.distractors(for: catalogue.words[id]!, using: &generator)
                XCTAssertEqual(wrong.count, 3)
                XCTAssertFalse(wrong.contains { $0.lowercased() == "tasty" }, "seed \(seed): \(wrong)")
                XCTAssertEqual(Set(wrong).count, 3)
            }
        }
    }

    func testWrongAnswersPreferTheSameKindOfWord() {
        var generator = SeededGenerator(seed: 3)
        let wrong = planner(learner()).distractors(for: catalogue.words["ramen"]!, using: &generator)
        let nouns = Set(catalogue.words.values.filter { $0.kind == "noun" && !$0.isName }.map(\.shortMeaning))
        XCTAssertTrue(wrong.allSatisfy(nouns.contains), "\(wrong)")
    }

    // MARK: Levels, EXP and what counts

    func testRecallRequiresACorrectAnswerAndCountsEachWordOnce() throws {
        var state = learner()
        state.markKnown("sushi")
        state.countClip(try XCTUnwrap(catalogue.clips.first))
        XCTAssertEqual(state.recalledCount, 0)
        _ = state.answer("sushi", right: false, current: 4, in: "c2")
        XCTAssertEqual(state.recalledCount, 0)
        for _ in 0..<2 { _ = state.answer("sushi", right: true, current: 2, in: "c2") }
        XCTAssertEqual(state.recalledCount, 1)
        let restored = try JSONDecoder().decode(LearnerState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(restored.recalledCount, 1)
    }

    func testMissesAndTimeAwayDetermineReviewOrder() throws {
        var state = learner()
        let old = Date(timeIntervalSince1970: 100)
        state.collect("sushi", from: "c2", at: old)
        state.collect("ramen", from: "c1", at: old.addingTimeInterval(1))
        XCTAssertEqual(state.reviewWords, ["sushi", "ramen"])
        let clip = try XCTUnwrap(catalogue.clips.first { $0.contains("sushi") && !$0.contains("ramen") })
        state.countClip(clip, at: old.addingTimeInterval(2))
        XCTAssertEqual(state.reviewWords, ["ramen", "sushi"])
        state.finishRound(missed: ["sushi"])
        XCTAssertEqual(state.reviewWords, ["sushi", "ramen"])
    }

    func testLevelsMoveForRightAndWrongAnswers() {
        var state = learner()
        XCTAssertEqual(state.collect("sushi", from: "c2"), LevelChange(wordID: "sushi", from: nil, to: 1))
        XCTAssertEqual(state.words["sushi"]?.number, 1)
        XCTAssertEqual(state.collect("ramen", from: "c1").to, 1)
        XCTAssertEqual(state.words["ramen"]?.number, 2)

        XCTAssertEqual(state.answer("sushi", right: true, current: 1, in: "c8").to, 2)
        XCTAssertEqual(state.answer("sushi", right: false, current: 2, in: "c8").to, 2, "wrong keeps the level")
        for level in 2...4 { _ = state.answer("sushi", right: true, current: level, in: "c8") }
        XCTAssertEqual(state.words["sushi"]?.level, 4, "never past the top level")

        // A placement-known word answered wrong drops to 2.
        let current = state.level(of: "gohan", in: catalogue.words, defaultBand: 2)
        XCTAssertEqual(current, 4)
        XCTAssertEqual(state.answer("gohan", right: false, current: current, in: "c3").to, 2)

        state.finishRound(missed: ["gohan"])
        XCTAssertEqual(state.missed, ["gohan"])
        state.markKnown("gohan")
        XCTAssertEqual(state.words["gohan"]?.level, 4)
        XCTAssertTrue(state.missed.isEmpty)
    }

    func testExpAndLevelThresholds() {
        XCTAssertEqual((1...4).map(Exp.threshold), [100, 300, 600, 1000])
        XCTAssertEqual(Exp.level(for: 0), 0)
        XCTAssertEqual(Exp.level(for: 99), 0)
        XCTAssertEqual(Exp.level(for: 100), 1)
        XCTAssertEqual(Exp.level(for: 599), 2)
        XCTAssertEqual(Exp.level(for: 600), 3)
        XCTAssertEqual(Exp.progress(for: 200), 0.5, accuracy: 0.0001)

        var state = learner()
        state.countClip(catalogue.clips[0])
        _ = state.answer("gohan", right: true, current: 3, in: "c3")
        _ = state.answer("mizu", right: false, current: 3, in: "c5")
        state.finishRound(missed: ["mizu"])
        XCTAssertEqual(state.exp, Exp.clip + Exp.rightAnswer + Exp.round)
    }

    func testAClipCountsAtEightyPercent() {
        XCTAssertTrue(StudyRules.counts(stayed: 4, duration: 5))
        XCTAssertFalse(StudyRules.counts(stayed: 3.9, duration: 5))
        var state = learner()
        state.countClip(catalogue.clips[1])
        XCTAssertEqual(state.watched, ["c2"])
        XCTAssertEqual(state.seenWords, ["sushi", "ga", "oishii"])
    }

    // MARK: Clip shape and lines

    func testClipShapeAndLines() {
        let byID = Dictionary(uniqueKeysWithValues: catalogue.clips.map { ($0.id, $0) })
        XCTAssertFalse(byID["c2"]!.isLandscape)
        XCTAssertTrue(byID["c3"]!.isLandscape)
        XCTAssertFalse(byID["c1"]!.isLandscape, "no size means portrait, as all v0 clips were")
        XCTAssertEqual(byID["c1"]!.sentenceLines.count, 1)
        XCTAssertEqual(byID["c7"]!.sentenceLines.map(\.english), ["Rice,", "I eat it."])
        XCTAssertEqual(byID["c7"]!.line(of: 3)?.from, 2)
    }

    // MARK: v0 learners

    func testSavedWordsMigrateToLevels() throws {
        let v0 = """
        {"language":"ja","topics":["food"],"caught":1,"known":["mizu"],
         "saved":[{"wordID":"ramen","clipID":"c1","savedAt":"2026-12-01T10:00:00Z","status":"new","timesSeen":1},
                  {"wordID":"sushi","clipID":"c2","savedAt":"2026-12-02T10:00:00Z","status":"caught","timesSeen":2}],
         "savedSentences":[{"clipID":"c2","savedAt":"2026-12-02T10:00:00Z"}]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let state = try decoder.decode(LearnerState.self, from: Data(v0.utf8))
        XCTAssertEqual(state.topics, ["food"])
        XCTAssertEqual(state.words["ramen"], WordRecord(level: 1, number: 1, clipID: "c1",
                                                        metAt: ISO8601DateFormatter().date(from: "2026-12-01T10:00:00Z")))
        XCTAssertEqual(state.words["sushi"]?.level, 4)
        XCTAssertEqual(state.words["sushi"]?.number, 2)
        XCTAssertEqual(state.words["mizu"]?.level, 4)
        XCTAssertNil(state.words["mizu"]?.number)
        XCTAssertTrue(state.preferences.handsFree, "A learner from before hands-free gets it on")

        // Written back, the v0 keys are gone and the records stay.
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let again = try decoder.decode(LearnerState.self, from: encoder.encode(state))
        XCTAssertEqual(again.words, state.words)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(state)) as? [String: Any])
        XCTAssertNil(raw["saved"])
    }

    // MARK: The daily goal

    /// The goal used to count clips (10, 25 or 50 a day) and now counts rounds of ten clips. A saved
    /// goal loads as the nearest of 1, 3 and 6 rounds, and a saved day with no round count has none.
    func testAClipGoalFromBeforeLoadsAsTheNearestRoundGoal() throws {
        func goal(_ saved: Int) throws -> DailyGoal {
            let json = #"{"topics":["food"],"preferences":{"goal":\#(saved)},"days":{"2026-12-08":{"clips":12,"seconds":60}}}"#
            let state = try JSONDecoder().decode(LearnerState.self, from: Data(json.utf8))
            XCTAssertEqual(state.days["2026-12-08"], PracticeDay(clips: 12, seconds: 60, rounds: 0))
            return state.preferences.goal
        }
        XCTAssertEqual(try goal(10), .one)
        XCTAssertEqual(try goal(25), .three)
        XCTAssertEqual(try goal(50), .six)
        XCTAssertEqual(try goal(1), .one)
        XCTAssertEqual(try goal(3), .three)
        XCTAssertEqual(try goal(6), .six)

        // Written back, the goal is its number of rounds.
        var state = LearnerState()
        state.preferences.goal = .six
        let again = try JSONDecoder().decode(LearnerState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(again.preferences.goal, .six)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(state.preferences)) as? [String: Any])
        XCTAssertEqual(raw["goal"] as? Int, 6)
    }

    // MARK: Hands-free

    /// Hands-free starts on, whatever the first build saved under `autoplay`, and a learner who turned
    /// it off keeps it off.
    func testHandsFreeStartsOnAndAnOffSwitchSticks() throws {
        let old = #"{"topics":["food"],"preferences":{"autoplay":false}}"#
        XCTAssertTrue(try JSONDecoder().decode(LearnerState.self, from: Data(old.utf8)).preferences.handsFree)
        var state = LearnerState()
        state.preferences.handsFree = false
        XCTAssertFalse(try JSONDecoder().decode(LearnerState.self, from: JSONEncoder().encode(state)).preferences.handsFree)
    }

    // MARK: The real content

    private let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("LangBang/Resources/Content")

    private func bundledCatalogue() throws -> Catalogue {
        try Self.load(clips: content.appendingPathComponent("clips.json"),
                      words: content.appendingPathComponent("words.json"))
    }

    func testFirstTimeLearnerGetsDesuThenTheBeginnerDeck() throws {
        let real = try bundledCatalogue()
        var state = learner { $0.placementBand = 0 }
        let levels: (String) -> Int? = { [state] in state.level(of: $0, in: real.words, defaultBand: 2) }
        let round = RoundPlanner.plan(clips: real.clips.reversed(), words: real.words, levels: levels, watched: [])
        XCTAssertEqual(round.newWords, ["desu"])
        XCTAssertEqual(CardKind(word: try XCTUnwrap(real.words["desu"])).title, "Polite ending")
        let opening = try XCTUnwrap(round.opening)
        XCTAssertEqual(opening.id, "real-66")
        XCTAssertEqual(round.clips.count, 10)
        let played = [opening] + round.clips
        XCTAssertEqual(played.map(\.id), [66, 72, 67, 73, 68, 74, 69, 75, 70, 76, 71].map { "real-\($0)" })
        XCTAssertEqual(round.examples(of: "desu", in: played), 11)
        state.collect("desu", from: opening.id)
        played.forEach { state.countClip($0) }
        XCTAssertEqual(state.recalledCount, 0)
        let planner = RoundPlanner(clips: real.clips, words: real.words) { [state] in
            state.level(of: $0, in: real.words, defaultBand: 2)
        }
        var generator = SeededGenerator(seed: 7)
        let checks = planner.tests(newWords: round.newWords, missed: [], counted: played, using: &generator)
        XCTAssertEqual(checks.map(\.wordID), ["desu", "kore", "basuketto", "konnichiwa", "koto"])
        XCTAssertEqual(checks.map { $0.choices[$0.answer] }, ["am, is, are", "this", "basketball", "hello", "also known as"])
        for check in checks { XCTAssertEqual(Set(check.choices).count, 4) }
        for check in checks {
            _ = state.answer(check.wordID, right: true, current: planner.levels(check.wordID), in: check.clip.id)
        }
        state.finishRound(missed: [])
        XCTAssertEqual(state.recalledCount, 5)
        XCTAssertEqual(state.reviewWords, ["desu"])
        let after = RoundPlanner(clips: real.clips, words: real.words) { [state] in
            state.level(of: $0, in: real.words, defaultBand: 2)
        }
        let next = RoundPlanner.plan(clips: real.clips, words: real.words, levels: after.levels,
                                     watched: state.watched, reviewWords: state.reviewWords)
        XCTAssertEqual(next.newWords, ["oishii"])
        XCTAssertEqual(next.clips.count, 10)
        XCTAssertEqual(next.clips.first?.id, "real-51")
        XCTAssertEqual(next.clips.first?.wordIDs, ["oishii", "desu"])
        let second = [try XCTUnwrap(next.opening)] + next.clips
        XCTAssertTrue(state.watched.isDisjoint(with: second.map(\.id)))
        for counted in [second, next.clips] {
            let quiz = after.tests(newWords: next.newWords, missed: [], counted: counted,
                                   reviewWords: state.reviewWords, using: &generator)
            XCTAssertEqual(Set(quiz.map(\.wordID)).count, 5)
            XCTAssertEqual(Set(quiz.map(\.clip.id)).count, 5)
            XCTAssertEqual(quiz.prefix(2).map(\.wordID), ["oishii", "desu"])
            XCTAssertNotEqual(quiz.first?.clip.id, "real-51")
            let returning = try XCTUnwrap(quiz.dropFirst().first)
            XCTAssertEqual(returning.clip.id, "real-51")
            XCTAssertEqual(returning.choices[returning.answer], "am, is, are")
        }
    }

    func testQuizUsesCountedTokensAndKeepsMissesAheadOfReturningWords() throws {
        let real = try bundledCatalogue()
        let planner = RoundPlanner(clips: real.clips, words: real.words) { _ in StudyRules.topLevel }
        var generator = SeededGenerator(seed: 7)
        let contracted = try XCTUnwrap(real.clips.first { $0.id == "real-35" })
        let plain = try XCTUnwrap(real.clips.first { $0.id == "real-43" })
        let skipped = planner.tests(newWords: ["oishii"], missed: [], counted: [contracted],
                                    reviewWords: ["desu"], using: &generator)
        XCTAssertFalse(skipped.contains { $0.wordID == "desu" })
        let quiz = planner.tests(newWords: ["oishii"], missed: ["kore"], counted: [contracted, plain],
                                 reviewWords: ["desu"], using: &generator)
        XCTAssertEqual(quiz.prefix(3).map(\.wordID), ["oishii", "kore", "desu"])
        XCTAssertEqual(quiz.first { $0.wordID == "desu" }?.clip.id, plain.id)
    }

    func testTenReplaysAndTwoMentionsInOneClipAreOneExample() throws {
        let real = try bundledCatalogue()
        let twice = try XCTUnwrap(real.clips.first { $0.id == "real-12" })
        let next = try XCTUnwrap(real.clips.first { $0.id == "real-33" })
        let unrelated = try XCTUnwrap(real.clips.first { $0.id == "real-66" })
        let round = RoundPlan(opening: twice, newWords: ["oishii"], clips: [unrelated, next])
        let replays = Array(repeating: twice, count: 10)
        XCTAssertEqual(round.examples(of: "oishii", in: []), 0)
        XCTAssertEqual(round.examples(of: "oishii", in: replays + [unrelated]), 1)
        XCTAssertEqual(round.examples(of: "oishii", in: replays + [next]), 2)
    }

    func testKaraokeLightsEveryWordAndSkipsPunctuation() throws {
        for clip in try bundledCatalogue().clips {
            for token in clip.tokens {
                let at = "\(clip.id): \(token.plain) at \(token.start)"
                XCTAssertEqual(token.isSpoken(at: (token.start + token.end) / 2), token.word != nil, at)
                XCTAssertFalse(token.isSpoken(at: token.end), at)
            }
        }
    }

    /// A learner misses the first word, hears it again in the next round and gets it right.
    func testMissedWordComesBackAfterTheNextNewWord() throws {
        let real = try bundledCatalogue()
        var state = learner()
        var generator = SeededGenerator(seed: 7)
        for number in 1...2 {
            let levels: (String) -> Int? = { [state] in state.level(of: $0, in: real.words, defaultBand: 2) }
            let plan = RoundPlanner.plan(clips: real.clips, words: real.words, levels: levels, watched: state.watched,
                                         reviewWords: state.missed)
            let opening = try XCTUnwrap(plan.opening)
            let word = try XCTUnwrap(plan.newWords.first)
            state.collect(word, from: opening.id)
            let watched = [opening] + plan.clips
            watched.forEach { state.countClip($0) }
            let planner = RoundPlanner(clips: real.clips, words: real.words) { [state] in
                state.level(of: $0, in: real.words, defaultBand: 2)
            }
            let checks = planner.tests(newWords: plan.newWords, missed: state.missed, counted: watched,
                                       reviewWords: state.missed, using: &generator)
            XCTAssertEqual(checks.count, 5)
            XCTAssertEqual(checks.first?.wordID, word)
            if number == 2 {
                XCTAssertEqual(checks.dropFirst().first?.wordID, "oishii")
            }
            var missed: [String] = []
            for check in checks {
                let right = number == 2 || check.wordID != word
                if !right { missed.append(check.wordID) }
                _ = state.answer(check.wordID, right: right, current: planner.levels(check.wordID), in: check.clip.id)
            }
            state.finishRound(missed: missed)
            XCTAssertEqual(state.words["oishii"]?.needsRefresh, number == 1)
            XCTAssertEqual(state.exp, number == 1 ? 240 : 500)
        }
    }

    /// Three rounds on the bundled clips.json and words.json, for placement results 1 and 2 (the
    /// default), played the way the app plays them: the card collects the new word, every clip counts,
    /// every answer is right. Each round opens on a clip with exactly one unknown word, then plays ten
    /// clips with no unknown word and five tests, with no clip twice in it. The opening rule in
    /// content.md makes the new word come back: 美味しい, 食べる and うまい, each said in the opening clip
    /// and in at least four of the ten after it. The counts are the ones `check_rounds.py` prints.
    func testThreeFullRoundsOnTheBundledContent() throws {
        let real = try bundledCatalogue()
        let study = try JSONDecoder().decode(StudyConfig.self,
                                             from: Data(contentsOf: content.appendingPathComponent("study.json")))
        XCTAssertEqual(study.placement.defaultResult, 2)
        let expected: [Int: [(word: String, opening: String, comesBack: Int)]] = [
            2: [("oishii", "real-33", 5), ("taberu", "real-62", 5), ("umai", "real-59", 5)],
            1: [("oishii", "real-33", 5), ("taberu", "real-62", 5), ("umai", "real-59", 4)],
        ]
        for (band, rounds) in expected.sorted(by: { $0.key > $1.key }) {
            var state = LearnerState()
            state.placementBand = band
            var generator = SeededGenerator(seed: 1)
            for (number, want) in zip(1..., rounds) {
                let review = state.reviewWords
                let name = "result \(band), round \(number)"
                let levels: (String) -> Int? = { [state] in state.level(of: $0, in: real.words, defaultBand: band) }
                let round = RoundPlanner.plan(clips: real.clips, words: real.words, levels: levels,
                                              watched: state.watched, reviewWords: review)
                let opening = try XCTUnwrap(round.opening, "\(name) has no opening clip")
                XCTAssertEqual(round.newWords, [want.word], name)
                XCTAssertEqual(opening.id, want.opening, name)
                XCTAssertTrue(opening.contains(want.word), name)
                XCTAssertEqual(round.clips.count, StudyRules.clipsPerRound, name)
                let holding = round.clips.filter { $0.contains(want.word) }.count
                XCTAssertGreaterThanOrEqual(holding, StudyRules.comesBack, name)
                XCTAssertEqual(holding, want.comesBack, name)
                XCTAssertEqual(round.clips.indices.filter { round.clips[$0].contains(want.word) },
                               (0..<holding).map { 2 * $0 }, name)

                for word in round.newWords { state.collect(word, from: opening.id) }
                let after: (String) -> Int? = { [state] in state.level(of: $0, in: real.words, defaultBand: band) }
                let planner = RoundPlanner(clips: real.clips, words: real.words, levels: after)
                for clip in round.clips {
                    XCTAssertTrue(planner.unknownWords(in: clip).isEmpty, "\(name): \(clip.id) holds an unknown word")
                }
                let played = [opening] + round.clips
                XCTAssertEqual(Set(played.map(\.id)).count, played.count, "\(name) plays a clip twice")
                XCTAssertTrue(state.watched.isDisjoint(with: played.map(\.id)), "\(name) repeats a watched clip")
                played.forEach { state.countClip($0) }

                let tests = planner.tests(newWords: round.newWords, missed: state.missed, counted: played,
                                          reviewWords: review, using: &generator)
                XCTAssertEqual(tests.count, StudyRules.testsPerRound, name)
                XCTAssertEqual(Set(tests.map(\.wordID)).count, StudyRules.testsPerRound, name)
                XCTAssertEqual(Set(tests.map(\.clip.id)).count, StudyRules.testsPerRound, name)
                XCTAssertEqual(tests.first?.wordID, want.word, "\(name) tests its new word first")
                if let previous = review.first {
                    XCTAssertEqual(tests.dropFirst().first?.wordID, previous, name)
                }
                for test in tests {
                    let word = try XCTUnwrap(real.words[test.wordID])
                    XCTAssertFalse(word.isGrammar || word.isName, "\(name) tests \(test.wordID)")
                    _ = state.answer(test.wordID, right: true, current: after(test.wordID), in: test.clip.id)
                }
                state.finishRound(missed: [])
            }
        }
    }
}
