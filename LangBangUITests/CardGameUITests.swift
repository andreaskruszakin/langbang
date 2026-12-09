import XCTest

/// The word cards as a game (CARDS.md, piece 2): the deal and the turn, the words counter, the card a
/// right answer pops out, the cards with Reduce Motion, and the lines the cards must never show. Every
/// wait is on a condition.
final class CardGameUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-traceHaptics", "-topics", "food", "-seed", "7"] + arguments
        app.launch()
        return app
    }

    private func card(_ app: XCUIApplication, _ value: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'stage-card' AND value == %@", value)).firstMatch
    }

    /// The card lands face down and has turned face up about 700ms later. A test can't watch a turn
    /// that short, so it reads the haptics: the whoosh as the deal starts, no tick (the card was never
    /// turned onto its back, so it landed face down), and the thud halfway through the turn, at the
    /// flight's 560ms plus 90ms plus half of the 620ms turn.
    func testCardLandsFaceDownThenTurns() {
        let app = launch([])
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6), "The card never turned face up")
        let trace = traced(app)
        XCTAssertEqual(Array(trace.map(\.name).prefix(2)), ["whoosh", "thud"], "\(trace)")
        let thud = trace[1].at - trace[0].at
        XCTAssertEqual(Double(thud), 560 + 90 + 0.48 * 620, accuracy: 250, "The turn came round at \(thud)ms")
    }

    /// "Play the clip" sends the card into the words counter, which counts it.
    func testPlayTheClipCountsTheWord() {
        let app = launch([])
        let seen = app.buttons["words-seen"]
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6))
        let before = count(seen)
        app.buttons["play-clip"].tap()
        let counted = NSPredicate { _, _ in self.count(seen) == before + 1 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: counted, object: nil)], timeout: 3),
                       .completed, "The counter read \(count(seen)), not \(before + 1)")
    }

    /// A right answer pops the word's card with its status pill, buzzes yes, and "+20 EXP" shows as the
    /// card lands in the level pill.
    func testRightAnswerShowsStatusAndExp() {
        let app = launch(["-jump", "tests", "-markRight"])
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10))
        right.tap()
        let pill = app.descendants(matching: .any)["status-pill"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 3), "No status pill")
        XCTAssertTrue(pill.label.contains("Rare now") || pill.label.contains(" is "), pill.label)
        let exp = app.descendants(matching: .any)["exp-pop"].firstMatch
        XCTAssertTrue(exp.waitForExistence(timeout: 5),
                      "No +20 EXP: " + app.debugDescription.split(separator: "\n").filter { $0.contains("EXP") || $0.contains("trace") }.joined(separator: " | "))
        XCTAssertTrue(app.staticTexts["haptic-trace"].label.contains("yes"))
    }

    /// With Reduce Motion the card is simply there, face up, with no flight.
    func testReduceMotionShowsTheCardStill() {
        let app = launch(["-reduceMotion"])
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6))
        XCTAssertFalse(card(app, "flying").exists)
        XCTAssertFalse(app.staticTexts["haptic-trace"].label.contains("whoosh"))
    }

    /// None of the lines the cards replaced shows anywhere in a round, its end or Your words.
    func testNoBannedLines() {
        let banned = ["New word!", "Legendary!", "Ooh, a tasty one.", "Clean round. That banged.", "Legendary. Look at you."]
        func check(_ app: XCUIApplication, _ where_: String) {
            for line in banned {
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", line)).firstMatch.exists,
                               "\"\(line)\" on \(where_)")
            }
        }
        var app = launch([])
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6))
        check(app, "the new word")
        app.terminate()
        app = launch(["-jump", "legendary"])
        XCTAssertTrue(app.buttons["keep-going"].waitForExistence(timeout: 12), "No Legendary showcase")
        check(app, "the round end")
        app.terminate()
        app = launch(["-seedWords", "-words"])
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 6))
        check(app, "Your words")
    }

    /// The hidden haptic trace, "whoosh@0 thud@858", as names and milliseconds.
    private func traced(_ app: XCUIApplication) -> [(name: String, at: Int)] {
        app.staticTexts["haptic-trace"].label.split(separator: " ").compactMap { entry in
            let parts = entry.split(separator: "@")
            guard parts.count == 2, let at = Int(parts[1]) else { return nil }
            return (String(parts[0]), at)
        }
    }

    private func count(_ pill: XCUIElement) -> Int {
        Int(pill.label.prefix { $0.isNumber }) ?? -1
    }
}
