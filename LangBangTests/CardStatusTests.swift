import Foundation
import XCTest
@testable import StudyEngine

/// The rules in CARDS.md's "How a card earns its status": status is right answers plus one, capped
/// at Legendary; a wrong answer never lowers it; a placed word starts Common.
final class CardStatusTests: XCTestCase {
    func testStatusIsRightAnswersPlusOneCappedAtLegendary() {
        XCTAssertEqual((0...5).map { CardStatus(rightAnswers: $0) }, [.common, .rare, .epic, .legendary, .legendary, .legendary])
        XCTAssertEqual(CardStatus(rightAnswers: -1), .common)

        var state = LearnerState()
        state.collect("sushi", from: "c2")
        XCTAssertEqual(state.status(of: "sushi"), .common)
        var changes: [LevelChange] = []
        for level in 1...5 { changes.append(state.answer("sushi", right: true, current: min(level, 4), in: "c2")) }
        XCTAssertEqual(changes.map(\.toStatus), [.rare, .epic, .legendary, .legendary, .legendary])
        XCTAssertEqual(changes.map(\.reachedLegendary), [false, false, true, false, false])
        XCTAssertEqual(state.words["sushi"]?.rightAnswers, CardStatus.rightAnswersToTop, "stored capped at 3")
    }

    func testAWrongAnswerNeverLowersTheStatusAndAsksForARefresh() {
        var state = LearnerState()
        state.collect("sushi", from: "c2")
        _ = state.answer("sushi", right: true, current: 1, in: "c2")
        _ = state.answer("sushi", right: true, current: 2, in: "c2")
        _ = state.answer("sushi", right: true, current: 3, in: "c2")
        let wrong = state.answer("sushi", right: false, current: 4, in: "c2")
        XCTAssertEqual(wrong.to, 2, "the level still drops from the top")
        XCTAssertEqual(wrong.fromStatus, .legendary)
        XCTAssertEqual(wrong.toStatus, .legendary, "the card keeps its status")
        XCTAssertFalse(wrong.statusUp)
        XCTAssertEqual(state.words["sushi"]?.needsRefresh, true)
        _ = state.answer("sushi", right: false, current: 2, in: "c2")
        XCTAssertEqual(state.status(of: "sushi"), .legendary)
        _ = state.answer("sushi", right: true, current: 2, in: "c2")
        XCTAssertEqual(state.words["sushi"]?.needsRefresh, false, "a right answer clears the refresh")
        XCTAssertEqual(state.status(of: "sushi"), .legendary)
    }

    func testAPlacedWordStartsCommon() {
        var state = LearnerState()
        state.placementBand = 5
        XCTAssertEqual(state.status(of: "gohan"), .common, "no record yet")
        state.markKnown("gohan")
        XCTAssertEqual(state.words["gohan"]?.level, StudyRules.topLevel)
        XCTAssertEqual(state.status(of: "gohan"), .common, "known is not earned")
        let right = state.answer("gohan", right: true, current: 4, in: "c3")
        XCTAssertEqual(right.fromStatus, .common)
        XCTAssertEqual(right.toStatus, .rare)
    }

    func testRecordsSavedBeforeStatusesLoadAsCommon() throws {
        let saved = #"{"words":{"ramen":{"level":3,"number":1,"clipID":"c1"}}}"#
        let state = try JSONDecoder().decode(LearnerState.self, from: Data(saved.utf8))
        XCTAssertEqual(state.words["ramen"]?.level, 3)
        XCTAssertEqual(state.status(of: "ramen"), .common)
        XCTAssertEqual(state.words["ramen"]?.needsRefresh, false)
    }

    func testKindComesFromTheContentElseThePartOfSpeech() throws {
        func word(_ pos: String, kind: String? = nil) throws -> Word {
            let kindKey = kind.map { #","cardKind":"\#($0)""# } ?? ""
            let json = #"{"id":"x","lemma":"x","romaji":"x","meanings":["x"],"pos":"\#(pos)","band":3\#(kindKey)}"#
            return try JSONDecoder().decode(Word.self, from: Data(json.utf8))
        }
        XCTAssertEqual(CardKind(word: try word("noun", kind: "food")), .food)
        XCTAssertEqual(CardKind(word: try word("verb (godan)")), .doing)
        XCTAssertEqual(CardKind(word: try word("i-adjective")), .describing)
        XCTAssertEqual(CardKind(word: try word("adverb")), .thing)
        XCTAssertEqual(CardKind(word: try word("noun", kind: "something new")), .thing, "an unknown kind still loads")
    }
}
