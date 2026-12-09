import XCTest

/// Onboarding from Hello to the feed (Docs/langbang/exercise-v1/ONBOARDING.md, "Checks"): every
/// step's headline in order, Check skipped once and passed on all six words once, and the feed
/// opening on the first word's card.
final class OnboardingUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// "We just met" skips Check and starts with English under every line.
    func testFourteenStepsSkippingTheCheck() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.walkOnboarding(level: "level-justMet", reason: "reason-anime", topics: ["anime"], goal: "goal-1")
        XCTAssertEqual(app.staticTexts["card-number"].label, "No. 1")
        let play = app.buttons["play-clip"]
        while play.waitForExistence(timeout: 1.5) { play.tap() }
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 5))
    }

    /// "It's getting serious" gets its own line on Good news, and all six words answered right
    /// lead on to Why.
    func testFourteenStepsPassingAllSixWords() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-seed", "7"]
        app.launch()
        app.walkOnboarding(level: "level-serious", check: .passAll, reason: "reason-travel", topics: ["food", "tokyo"],
                           goal: "goal-6", smallCard: "You already know the hard part.")
    }
}

extension XCUIApplication {
    enum CheckPath { case skip, passAll }

    /// The right meaning of each word in study.json's placement test, in order.
    static let placementAnswers = ["eat", "tasty", "recipe", "recording", "ultimate", "salt rice ball"]

    /// Walks all fourteen onboarding steps from a fresh launch, asserting each headline, and waits
    /// for the feed's first new-word card (or, past all six words, its first clip). `topics` are the
    /// ones `reason` should have picked.
    func walkOnboarding(level: String, check: CheckPath = .skip, reason: String, topics: [String], goal: String,
                        smallCard: String = "You’re not bad at languages.", file: StaticString = #filePath,
                        line: UInt = #line) {
        func expect(_ text: String, timeout: TimeInterval = 3) {
            XCTAssertTrue(staticTexts[text].firstMatch.waitForExistence(timeout: timeout), "No \"\(text)\" on screen",
                          file: file, line: line)
        }
        let next = buttons["continue"]

        expect("Language learning with benefits", timeout: 6)
        buttons["get-started"].tap()

        expect("Who do you want to get to know?")
        XCTAssertFalse(buttons["language-ko"].isEnabled, file: file, line: line)
        next.tap()

        expect("How far have you two gone?")
        XCTAssertFalse(next.isEnabled, file: file, line: line)
        buttons[level].tap()
        next.tap()

        expect("Prove it")
        XCTAssertTrue(staticTexts["placement-question"].waitForExistence(timeout: 3), file: file, line: line)
        switch check {
        case .skip:
            buttons["skip-placement"].tap()
        case .passAll:
            for answer in Self.placementAnswers {
                let button = buttons[answer]
                XCTAssertTrue(button.waitForExistence(timeout: 3), "No answer \"\(answer)\"", file: file, line: line)
                button.tap()
            }
        }

        expect("What’s it for?", timeout: 5)
        XCTAssertFalse(next.isEnabled, file: file, line: line)
        buttons[reason].tap()
        next.tap()

        expect("Good news.")
        expect(smallCard)
        next.tap()

        expect("Here’s how it goes down")
        buttons["got-it"].tap()

        expect("What are you into?")
        for topic in topics {
            XCTAssertTrue(buttons["topic-\(topic)"].isSelected, "topic-\(topic) not picked", file: file, line: line)
        }
        next.tap()

        expect("How long can you last?")
        buttons[goal].tap()
        next.tap()

        XCTAssertTrue(descendants(matching: .any)["building"].firstMatch.waitForExistence(timeout: 3), file: file, line: line)
        let rounds = Int(goal.split(separator: "-").last ?? "3") ?? 3
        expect("\(rounds == 1 ? "1 round" : "\(rounds) rounds") a day is \(rounds * 30) new words a month", timeout: 6)
        buttons["commit"].tap()

        expect("Everyone’s doing it")
        next.tap()

        expect("Want us to text you?")
        buttons["skip-reminder"].tap()

        expect("Ready to bang?")
        buttons["start"].tap()
        // A learner who passes all six words can know every word in today's clips; then the feed
        // opens on a clip with no card.
        let card = descendants(matching: .any)["new-word-card"].firstMatch
        let clip = descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 6) || (check == .passAll && clip.exists),
                      "The feed didn't open on a new-word card", file: file, line: line)
    }
}
