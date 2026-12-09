import XCTest

/// Drives the app at a watchable pace while the simulator records, for hand-backs and demos. Two
/// takes: the fourteen onboarding screens, and one whole round with the dictionary, More, Words and
/// Talk. It is a script, not a test: it skips unless LANGBANG_RECORD=1 is set for the test runner
/// (`TEST_RUNNER_LANGBANG_RECORD=1 xcodebuild test ... -only-testing:LangBangUITests/WalkthroughRecording/testRound`).
/// `scripts/langbang-walkthrough.sh` records it.
final class WalkthroughRecording: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LANGBANG_RECORD"] == "1", "Recording script; set LANGBANG_RECORD=1")
        continueAfterFailure = false
    }

    func testOnboarding() {
        app.launchArguments = ["-reset", "-muted"]
        app.launch()

        // Hello: the word pills drift through glass Bang.
        XCTAssertTrue(app.buttons["get-started"].waitForExistence(timeout: 5))
        hold(3.5)
        app.buttons["get-started"].tap()

        // Language (Bang poked once), level, Check (one word right, then a miss), why, good news,
        // how it works, topics, daily, building, the number, reviews, the reminder offer, and
        // Ready's last button held, then the card turning.
        hold(2)
        app.buttons["bang"].tap()
        hold(1.6)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["level-fewWords"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.staticTexts["placement-question"].waitForExistence(timeout: 3))
        hold(2)
        app.buttons["eat"].tap()
        hold(2)
        app.buttons["placement-answer-0"].tap()
        // A right answer asks the next word, so skip from there; a miss ends the test by itself.
        if !app.buttons["reason-anime"].waitForExistence(timeout: 2.5) { app.buttons["skip-placement"].tap() }
        XCTAssertTrue(app.buttons["reason-anime"].waitForExistence(timeout: 8))
        hold(1)
        app.buttons["reason-anime"].tap()
        hold(0.6)
        app.buttons["reason-people"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(3)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["got-it"].waitForExistence(timeout: 3))
        hold(4.5)
        app.buttons["got-it"].tap()
        hold(1.5)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["goal-3"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["commit"].waitForExistence(timeout: 6))
        hold(3)
        app.buttons["commit"].tap()
        hold(3)
        app.buttons["continue"].tap()
        hold(2.5)
        app.buttons["skip-reminder"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 4))
        hold(2)
        app.buttons["start"].press(forDuration: 1.1)
        hold(2.5)
        app.buttons["start-watching"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 6))
        hold(3)
    }

    /// One whole round as the app starts: the cards on their countdown, each clip repeating until
    /// it has counted and the take swipes on, the dictionary and More on the way, five tests, the
    /// round end, then the Words and Talk tabs.
    func testRound() {
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        // The cards move on by themselves; the first clip then plays.
        // The tests page loads below the last clip before it is in front, so go by the clip in front.
        let tests = app.descendants(matching: .any)["test-page"].firstMatch
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        let counted = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'active-clip' AND value == 'counted'")).firstMatch
        var clips = 0
        while front.exists, clips < 20 {
            XCTAssertTrue(counted.waitForExistence(timeout: 60))
            hold(1)
            if clips == 1 {
                // A word in the dictionary.
                let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).allElementsBoundByIndex
                (tokens.first { $0.isHittable } ?? tokens[0]).tap()
                hold(2.5)
                app.buttons["Kanji"].tap()
                hold(2)
                app.swipeDown(velocity: .fast)
                hold(1)
            }
            if clips == 2 {
                // The More sheet with the hands-free switch.
                onScreen("more").tap()
                hold(3)
                app.swipeDown(velocity: .fast)
                hold(1)
            }
            app.swipeUp()
            clips += 1
            _ = counted.waitForNonExistence(timeout: 3)
        }
        XCTAssertTrue(tests.waitForExistence(timeout: 5))
        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        let open = app.buttons.matching(NSPredicate(format: "identifier == 'answer-0' AND enabled == true")).firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            XCTAssertTrue(open.waitForExistence(timeout: 20))
            hold(1.6)
            app.buttons.matching(NSPredicate(format: "identifier == 'answer-\(answered % 4)' AND enabled == true")).firstMatch.tap()
            answered += 1
            hold(2.2)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        hold(3)
        app.buttons["next-word"].tap()
        // The next round opens on its new-word card, which hides the tab bar until its countdown runs out.
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        hold(2)

        app.tabBars.buttons["Words"].tap()
        hold(2.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'word-'")).firstMatch.tap()
        hold(3)
        app.swipeDown(velocity: .fast)
        hold(1.5)
        app.tabBars.buttons["Talk"].tap()
        hold(3)
        app.tabBars.buttons["Watch"].tap()
        hold(2)
    }

    /// The onboarding stills a launch argument can't reach: a row picked and Bang answering it, the
    /// longest bubble, and Ready's card turned over. Writes PNGs to LANGBANG_STILLS, a folder on the
    /// Mac (`scripts/langbang-shots.sh` passes it).
    func testPickedStills() throws {
        let folder = try XCTUnwrap(ProcessInfo.processInfo.environment["LANGBANG_STILLS"])
        func still(_ name: String, after seconds: TimeInterval = 1.4) {
            hold(seconds)
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
        }
        func open(_ step: Int) {
            app.terminate()
            app.launchArguments = ["-reset", "-muted", "-onboardingStep", "\(step)"]
            app.launch()
            XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 5))
            hold(1.6)
        }
        open(2)
        app.buttons["level-fewWords"].tap()
        still("onboarding-03-level-picked")
        open(4)
        app.buttons["reason-anime"].tap()
        hold(0.5)
        app.buttons["reason-people"].tap()
        still("onboarding-05-why-picked")
        open(8)
        app.buttons["goal-6"].tap()
        still("onboarding-09-daily-picked")
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["commit"].waitForExistence(timeout: 8))
        still("onboarding-11-result-all-night", after: 2.5)
        open(13)
        app.buttons["start"].press(forDuration: 1.1)
        XCTAssertTrue(app.buttons["start-watching"].waitForExistence(timeout: 4))
        still("onboarding-14-ready-turned")
    }

    /// The four card moments for the hand-back, before and after: a new word, a right answer, the
    /// round end and Your words. Runs on any build of the app, so the same script takes the stills
    /// from `main` and from a branch. LANGBANG_STILLS is the folder; LANGBANG_END_JUMP picks the round
    /// end (`legendary` brings a card to Legendary, which a build without word cards doesn't know).
    func testCardStills() throws {
        let environment = ProcessInfo.processInfo.environment
        let folder = try XCTUnwrap(environment["LANGBANG_STILLS"])
        func still(_ name: String) {
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
        }
        func launch(_ arguments: [String]) {
            app.terminate()
            app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7"] + arguments
            app.launch()
        }

        launch([])
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 6))
        hold(2.6)
        still("cards-1-new-word")

        launch(["-jump", "tests"])
        for index in 0..<4 {
            let answer = app.buttons.matching(NSPredicate(format: "identifier == 'answer-\(index)' AND enabled == true")).firstMatch
            XCTAssertTrue(answer.waitForExistence(timeout: 10))
            answer.tap()
            if (app.buttons["answer-\(index)"].value as? String) == "Right" {
                hold(1.7)
                still("cards-2-right-answer")
                break
            }
            hold(1.8)
        }

        launch(["-jump", environment["LANGBANG_END_JUMP"] ?? "legendary"])
        XCTAssertTrue(app.descendants(matching: .any)["round-end"].firstMatch.waitForExistence(timeout: 8))
        hold(1.8)
        still("cards-3-round-end")
        hold(3.2)
        still("cards-3-round-end-legendary")

        launch(["-seedWords", "-words"])
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 6))
        hold(2)
        still("cards-4-your-words")
    }

    /// The rail exists once per page in the feed; this is the copy on the page in view.
    private func onScreen(_ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }

    /// Lets the viewer look. A recording needs pacing that a test never would.
    private func hold(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "hold")], timeout: seconds)
    }
}
