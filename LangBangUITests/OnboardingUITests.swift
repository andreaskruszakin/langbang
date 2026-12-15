import XCTest

/// Onboarding from Hello to the feed (Docs/langbang/exercise-v1/ONBOARDING.md, "Checks" and the fun
/// pass's checks): every step's voice A headline in order, the main button asleep until a pick,
/// Bang's line changing when something is picked, Check skipped once and passed on all six words
/// once, and the last button reaching the feed's first word card.
final class OnboardingUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// "We just met" goes straight past Check and starts with English under every line.
    func testFourteenStepsSkippingTheCheck() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.walkOnboarding(level: "level-justMet", reason: "reason-anime", topics: ["anime"], goal: "goal-1")
        XCTAssertEqual(app.staticTexts["card-number"].label, "No. 1")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "First word"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertEqual(app.staticTexts["card-word"].label, "です")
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

    /// Every tap in onboarding buzzes: a pick ticks, the main button ba-bangs, Good news lands with a
    /// thud, and each How it works row taps as it arrives. The trace names each haptic as it fires,
    /// since no test can feel one.
    func testOnboardingBuzzesOnEveryMove() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-traceHaptics", "-onboardingStep", "4"]
        app.launch()
        let reason = app.buttons["reason-anime"]
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        reason.tap()
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 3))
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Good news lands")], timeout: 1.5)
        app.buttons["continue"].tap()
        let rows = NSPredicate { _, _ in self.buzzes(app).filter { $0 == "ob-roll" }.count >= 3 }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: rows, object: nil)], timeout: 4)
        let fired = buzzes(app)
        XCTAssertEqual(Array(fired.prefix(2)), ["ob-tick", "ob-baBang"], "\(fired)")
        XCTAssertTrue(fired.contains("ob-thud"), "Good news landed without a thud: \(fired)")
        XCTAssertEqual(fired.filter { $0 == "ob-baBang" }.count, 2, "\(fired)")
        XCTAssertEqual(fired.filter { $0 == "ob-roll" }.count, 3, "How it works rows: \(fired)")
    }

    /// The onboarding haptics in the hidden trace, in order: "ob-tick", "ob-baBang".
    private func buzzes(_ app: XCUIApplication) -> [String] {
        app.staticTexts["haptic-trace"].label.split(separator: " ")
            .compactMap { $0.split(separator: "@").first.map(String.init) }
            .filter { $0.hasPrefix("ob-") }
    }

    /// A tap on Ready's face-down card turns it over, the same as the last button does.
    func testTappingTheReadyCardTurnsIt() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-onboardingStep", "13"]
        app.launch()
        let card = app.descendants(matching: .any)["ready-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start"].exists)
        card.tap()
        XCTAssertTrue(app.buttons["start-watching"].waitForExistence(timeout: 3), "The card didn't turn over")
    }

    /// Dropping the only pick on Why puts the main button back to sleep.
    func testUnpickingTheLastReasonPutsContinueToSleep() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-onboardingStep", "4"]
        app.launch()
        let reason = app.buttons["reason-anime"]
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        reason.tap()
        XCTAssertTrue(app.buttons["continue"].isEnabled)
        reason.tap()
        XCTAssertFalse(reason.isSelected)
        XCTAssertFalse(app.buttons["continue"].isEnabled)
    }

    /// Two quick taps on the main button move one screen, not two.
    func testADoubleTapMovesOneScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-onboardingStep", "4"]
        app.launch()
        XCTAssertTrue(app.buttons["reason-anime"].waitForExistence(timeout: 5))
        app.buttons["reason-anime"].tap()
        app.buttons["continue"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        XCTAssertTrue(app.staticTexts["You’re not bad at languages."].waitForExistence(timeout: 3),
                      "On screen: \(app.staticTexts.allElementsBoundByIndex.prefix(6).map(\.label))")
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: 1.5)
        XCTAssertFalse(app.staticTexts["Here’s how it goes down"].exists)
    }

    /// Refusing notifications still lands on Ready, with the reminder off. The phone asks once per
    /// install, so this checks the refusal only when the alert shows.
    func testRefusedReminderStillReachesReady() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-onboardingStep", "12"]
        app.launch()
        XCTAssertTrue(app.buttons["remind-me"].waitForExistence(timeout: 5))
        app.buttons["remind-me"].tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        guard alert.waitForExistence(timeout: 4) else {
            throw XCTSkip("Notifications were already decided on this install")
        }
        alert.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Ready to bang?"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Off"].exists)
    }
}

extension XCUIApplication {
    enum CheckPath { case skip, passAll }

    /// The right meaning of each word in study.json's placement test, in order.
    static let placementAnswers = ["rice", "fried chicken", "recipe", "recording", "ultimate", "salt rice ball"]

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
        /// Bang's bubble, once it says `text`.
        // Reads the bubble every tenth of a second: a line said on the way out of a screen ("Not
        // now") is up for about a second, shorter than a predicate expectation's polling.
        func expectBang(_ text: String) {
            let bubble = staticTexts["bang-line"]
            let deadline = Date.now.addingTimeInterval(3)
            var heard = "nothing"
            while Date.now < deadline {
                if bubble.exists { heard = bubble.label }
                if heard == text { return }
                _ = XCTWaiter.wait(for: [XCTestExpectation(description: "tick")], timeout: 0.1)
            }
            XCTFail("Bang said \"\(heard)\", not \"\(text)\"", file: file, line: line)
        }

        expect("Language learning with benefits", timeout: 6)
        buttons["get-started"].tap()

        expect("Who’s your type?")
        expectBang("Japanese is ready. The others are still getting dressed.")
        // A language that isn't ready can't be picked; Bang says why.
        buttons["language-ko"].tap()
        expectBang("Patience. Still getting dressed.")
        XCTAssertFalse(buttons["language-ko"].isSelected, file: file, line: line)
        next.tap()

        expect("How far have you two gone?")
        expectBang("No judgement. I’ll check anyway.")
        XCTAssertFalse(next.isEnabled, "Continue is awake before a pick", file: file, line: line)
        buttons[level].tap()
        XCTAssertTrue(next.isEnabled, file: file, line: line)
        let answers = ["level-justMet": "Fresh. I like fresh.", "level-fewWords": "So you’ve flirted.",
                       "level-conversation": "Look at you two.", "level-serious": "Should I leave you two alone?"]
        expectBang(answers[level] ?? "")
        next.tap()

        if level == "level-justMet" {
            // Someone who knows no Japanese isn't asked which words they know.
            expect("What’s got you so keen?", timeout: 5)
            XCTAssertFalse(staticTexts["Prove it"].exists, "\"We just met\" still got the check", file: file, line: line)
        } else {
            expect("Prove it")
            XCTAssertTrue(staticTexts["placement-question"].waitForExistence(timeout: 3), file: file, line: line)
            switch check {
            case .skip:
                buttons["skip-placement"].tap()
            case .passAll:
                for answer in Self.placementAnswers {
                    let button = buttons[answer]
                    XCTAssertTrue(button.waitForExistence(timeout: 4), "No answer \"\(answer)\"", file: file, line: line)
                    button.tap()
                }
            }
        }

        expect("What’s got you so keen?", timeout: 5)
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
        XCTAssertFalse(next.isEnabled, file: file, line: line)
        buttons[goal].tap()
        next.tap()

        XCTAssertTrue(descendants(matching: .any)["building"].firstMatch.waitForExistence(timeout: 3), file: file, line: line)
        let rounds = Int(goal.split(separator: "-").last ?? "3") ?? 3
        expect("You’re 92% ready to bang Japanese", timeout: 7)
        expectBang("The other 8% is showing up. \(rounds == 1 ? "1 round" : "\(rounds) rounds") a day is \(rounds * 30) new words a month.")
        buttons["commit"].tap()

        expect("Everyone’s doing it")
        next.tap()

        expect("Want me to text you?")
        buttons["skip-reminder"].tap()
        expectBang("Playing hard to get. Fine.")

        expect("Ready to bang?", timeout: 4)
        buttons["start"].tap()
        let watch = buttons["start-watching"]
        XCTAssertTrue(watch.waitForExistence(timeout: 3), "The card didn't turn over", file: file, line: line)
        watch.tap()
        // A learner who passes all six words can know every word in today's clips; then the feed
        // opens on a clip with no card.
        let card = descendants(matching: .any)["new-word-card"].firstMatch
        let clip = descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 6) || (check == .passAll && clip.exists),
                      "The feed didn't open on a new-word card", file: file, line: line)
    }
}
