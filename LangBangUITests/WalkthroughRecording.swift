import XCTest

/// Drives the app at a watchable pace while the simulator records, for hand-backs and demos. Four
/// takes: the fourteen onboarding screens, one whole round with the dictionary, More, Words and
/// Talk, a live call with Bang, and the full run, which is all three in one go. It is a script,
/// not a test: it skips unless LANGBANG_RECORD=1 is set for the test runner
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
        walkOnboarding()
        hold(3)
    }

    /// The whole app in one take: onboarding from its first screen with Food picked, the round it
    /// leads into, then a call with Bang. The call is live, so this take needs the network and a
    /// microphone, and the simulator must already be allowed the microphone
    /// (`scripts/langbang-walkthrough.sh` grants it).
    func testFullRun() {
        app.launchArguments = ["-reset", "-muted", "-markRight", "-seed", "7"]
        app.launch()
        walkOnboarding(topics: ["food"])
        walkRound()
        walkTalk()
        app.buttons["tab-watch"].tap()
        hold(2)
    }

    /// The call with Bang alone, from a learner with a few words: the last part of the full run.
    func testTalk() {
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seedWords"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-watch"].waitForExistence(timeout: 20))
        walkTalk()
    }

    /// The fourteen onboarding screens, up to the first new-word card. `topics` leaves exactly those
    /// topics picked on the topics screen; nil keeps the ones the reasons picked.
    private func walkOnboarding(topics: [String]? = nil) {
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
        // The first word, ご飯, answered right, then a miss on 唐揚げ, which ends the check by itself.
        app.buttons["rice"].tap()
        XCTAssertTrue(app.buttons["fried chicken"].waitForExistence(timeout: 4))
        hold(2)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'placement-answer-' AND label != 'fried chicken'"))
            .firstMatch.tap()
        // Should the check ask on, skip from there.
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
        if let topics {
            // Picks first, so the screen never has nothing picked.
            let chips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'topic-' AND NOT identifier BEGINSWITH 'topic-soon-'"))
            let all = chips.allElementsBoundByIndex
            for chip in all where topics.contains(String(chip.identifier.dropFirst(6))) && !chip.isSelected {
                chip.tap()
                hold(0.8)
            }
            for chip in all where !topics.contains(String(chip.identifier.dropFirst(6))) && chip.isSelected {
                chip.tap()
                hold(0.8)
            }
            hold(0.8)
        }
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
    }

    /// One whole round as the app starts: the cards on their countdown, each bang playing once and
    /// the next coming by itself, the dictionary and More on the way, five tests answered right so
    /// each card pops up a status, the round end's hand and its countdown, then a card dealt up from
    /// Words and the Talk tab.
    func testRound() {
        app.launchArguments = ["-reset", "-muted", "-markRight", "-topics", "food", "-seed", "7"]
        app.launch()
        walkRound()
        app.buttons["tab-talk"].tap()
        hold(3)
        app.buttons["tab-watch"].tap()
        hold(2)
    }

    /// One round from its new-word card to the next round's, then a card and the dictionary from Words.
    private func walkRound() {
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
            if clips == 1 {
                // A word in the dictionary.
                let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).allElementsBoundByIndex
                (tokens.first { $0.isHittable } ?? tokens[0]).tap()
                hold(2.5)
                app.buttons["full-dictionary"].tap()
                app.buttons["Kanji"].tap()
                hold(2)
                app.swipeDown(velocity: .fast)
                hold(1)
            }
            if clips == 2 {
                // The tools under the dots, then the More sheet with the hands-free switch.
                onScreen("clip-tools").tap()
                hold(1)
                onScreen("more").tap()
                hold(3)
                app.swipeDown(velocity: .fast)
                hold(1)
            }
            // Hands-free: the bang moves on when it ends.
            clips += 1
            _ = counted.waitForNonExistence(timeout: 8)
        }
        XCTAssertTrue(tests.waitForExistence(timeout: 5))
        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            XCTAssertTrue(right.waitForExistence(timeout: 20))
            hold(1.6)
            right.tap()
            answered += 1
            hold(2.2)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        // The round end counts down into the next round by itself.
        XCTAssertTrue(roundEnd.waitForNonExistence(timeout: 20))
        // The next round opens on its new-word card, which hides the tab bar until its countdown runs out.
        XCTAssertTrue(app.buttons["tab-watch"].waitForExistence(timeout: 20))
        hold(2)

        app.buttons["tab-words"].tap()
        hold(2.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'word-'")).firstMatch.tap()
        hold(2.5)
        app.buttons["open-dictionary"].tap()
        hold(2.5)
        app.swipeDown(velocity: .fast)
        hold(1.5)
    }

    /// A live call from the Talk tab: Bang calls and asks his first question, and the call ends.
    /// If someone at the Mac answers out loud in the six seconds after he asks, the take stays for
    /// Bang's reply. The take goes by the bubble's words: in a recording on the simulator the
    /// status did not reach "Your turn" within thirty seconds of the question.
    private func walkTalk() {
        app.buttons["tab-talk"].tap()
        hold(2.5)
        let button = app.buttons["talk-button"]
        button.tap()
        let bubble = app.staticTexts["talk-bubble"]
        XCTAssertTrue(bubble.waitForExistence(timeout: 10), "The call never opened")
        XCTAssertTrue(changes(bubble, from: "…", within: 25), "Bang never said anything")
        let asked = bubble.label
        // Long enough for Bang to finish his question out loud.
        hold(4)
        let heard = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'You:'")).firstMatch
        if heard.waitForExistence(timeout: 6), changes(bubble, from: asked, within: 20) {
            // Bang's reply, said out loud.
            hold(7)
        }
        button.tap()
        XCTAssertTrue(app.staticTexts["Say it out loud"].waitForExistence(timeout: 5))
        hold(2)
    }

    /// True once `element`'s label reads something other than `text`.
    private func changes(_ element: XCUIElement, from text: String, within seconds: TimeInterval) -> Bool {
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", text), object: element)
        return XCTWaiter.wait(for: [moved], timeout: seconds) == .completed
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
    /// from `main` and from a branch. LANGBANG_STILLS is the folder; LANGBANG_END_JUMP=end stops at
    /// the plain round end, for a build without word cards, which has no Legendary showcase.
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
        let stage = app.descendants(matching: .any)["stage-card"].firstMatch
        if stage.waitForExistence(timeout: 6) {
            let face = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'stage-card' AND value == 'face up'")).firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 4))
            still("cards-1-new-word")
            stage.tap()
            let back = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'stage-card' AND value == 'face down'")).firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 3))
            still("cards-1-back")
        } else {
            still("cards-1-new-word")
        }

        launch(["-jump", "tests", "-markRight"])
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10))
        right.tap()
        // The illustration has finished turning by 0.54s and leaves before the next speaker.
        hold(0.56)
        still("cards-2-right-answer")

        launch(["-jump", "end"])
        XCTAssertTrue(app.descendants(matching: .any)["round-end"].firstMatch.waitForExistence(timeout: 8))
        hold(1.8)
        still("cards-3-round-end")
        // A build without word cards has no showcase; the before run stops at the plain round end.
        if environment["LANGBANG_END_JUMP"] != "end" {
            launch(["-jump", "legendary"])
            // "Keep going" waits, faded and disabled, until the card has come round gold.
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'keep-going' AND enabled == true"))
                .firstMatch.waitForExistence(timeout: 12))
            hold(0.6)
            still("cards-3-round-end-legendary")
        }

        launch(["-seedWords", "-words"])
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 6))
        hold(2)
        still("cards-4-your-words")
        // A build without word cards stops here; the awkward cases need the new cards.
        guard environment["LANGBANG_END_JUMP"] != "end" else { return }
        for word in ["mechakucha", "konbini"] {
            app.buttons["word-\(word)"].tap()
            XCTAssertTrue(app.buttons["open-dictionary"].waitForExistence(timeout: 3))
            hold(1.4)
            still("case-long-\(word)")
            app.descendants(matching: .any)["close-card"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
            XCTAssertTrue(app.buttons["open-dictionary"].waitForNonExistence(timeout: 3))
        }

        launch(["-words"])
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 6))
        hold(1)
        still("case-empty-collection")

        // Every test answered wrong: the hand is dealt and nothing comes forward.
        launch(["-jump", "tests", "-markRight"])
        let wrong = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-' AND NOT identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            XCTAssertTrue(wrong.waitForExistence(timeout: 10))
            wrong.tap()
            answered += 1
            _ = wrong.waitForNonExistence(timeout: 2)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 8))
        hold(2)
        still("case-nothing-moved-up")
    }

    /// The study flow gaps for the hand-back, before and after: round 1's first card, a check while
    /// its clip plays and once it asks, the level and the words counter, and Sources. Runs on any
    /// build, so the same script takes the stills from `main` and from a branch. LANGBANG_STILLS is
    /// the folder.
    func testFlowStills() throws {
        let folder = try XCTUnwrap(ProcessInfo.processInfo.environment["LANGBANG_STILLS"])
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
        still("flow-1-first-card")

        launch(["-jump", "tests"])
        XCTAssertTrue(app.descendants(matching: .any)["test-page"].firstMatch.waitForExistence(timeout: 6))
        // The first check's clip runs two seconds, so the shot is taken the moment the page shows.
        still("flow-2-check-start")
        XCTAssertTrue(app.buttons["answer-0"].waitForExistence(timeout: 10))
        hold(1.2)
        still("flow-3-check-asking")

        launch(["-jump", "clip"])
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'active-clip' AND value == 'counted'")).firstMatch
            .waitForExistence(timeout: 30))
        hold(1.5)
        still("flow-4-level-and-counter")

        launch(["-settings"])
        let sources = app.buttons["settings-sources"]
        XCTAssertTrue(sources.waitForExistence(timeout: 6))
        sources.tap()
        hold(1.5)
        let data = app.staticTexts["Pitch accent: Kanjium, CC BY-SA 4.0"]
        var swipes = 0
        while !data.isHittable, swipes < 12 {
            app.swipeUp()
            swipes += 1
        }
        hold(1)
        still("flow-5-sources")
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
