import XCTest

/// `scripts/langbang-walkthrough.sh` sets LANGBANG_RECORD for these paced simulator takes.
/// Keep them out of regular test runs, especially the two that call Bang.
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
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 6))
        hold(3)
    }

    /// Querying the accessibility tree during playback stalls the recorded swipes.
    /// Leave the card, both plays of all eleven clips and the quiz replay uninterrupted.
    func testFirstWord() {
        app.launchArguments = ["-reset", "-muted", "-markRight", "-seed", "7"]
        app.launch()
        walkOnboarding(topics: ["food"])
        hold(46)
        let answer = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["test-question"].label.contains("です"))
        answer.tap()
        hold(3)
    }

    /// Follow です from the first card through its return in 美味しいです and the next quiz.
    /// The live call needs network access and the microphone permission the script grants.
    func testFullRun() {
        app.launchArguments = ["-reset", "-muted", "-markRight", "-seed", "7"]
        app.launch()
        walkOnboarding(topics: ["food"])
        walkRound()
        walkRound(showTools: true)
        walkProgress()
        walkTalk()
        app.buttons["tab-settings"].tap()
        hold(2.5)
        app.swipeUp()
        hold(2)
        app.buttons["settings-reset"].tap()
        let reset = app.alerts.buttons["Reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 3))
        hold(1.5)
        reset.tap()
        XCTAssertTrue(app.buttons["get-started"].waitForExistence(timeout: 5))
        hold(3)
    }

    /// The call alone, with a few words already collected.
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

        // Language (Bang poked once), level, Check, why, good news,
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
        // Missing the first question places us at the beginning, with です still to learn.
        XCTAssertTrue(app.buttons["rice"].exists)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'placement-answer-' AND label != 'rice'"))
            .firstMatch.tap()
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
    }

    /// One round, the dictionary, the collection and the Talk tab.
    func testRound() {
        app.launchArguments = ["-reset", "-muted", "-markRight", "-topics", "food", "-seed", "7"]
        app.launch()
        walkRound(showTools: true)
        walkProgress()
        app.buttons["tab-talk"].tap()
        hold(3)
        app.buttons["tab-watch"].tap()
        hold(2)
    }

    private func walkRound(showTools: Bool = false) {
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 15))
        if showTools {
            // Let the opening clip and the two-word line play before pausing the deck.
            hold(12)
            onScreen("clip-tools").tap()
            let handsFree = app.switches["more-hands-free"]
            XCTAssertTrue(handsFree.waitForExistence(timeout: 4))
            hold(2)
            handsFree.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            XCTAssertTrue(handsFree.waitForNonExistence(timeout: 3))
            hold(1)
            let finger = front.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            finger.doubleTap()
            hold(1.5)
            finger.press(forDuration: 0.2, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -175)),
                         withVelocity: .slow, thenHoldForDuration: 0.6)
            hold(2)
            front.swipeDown(velocity: .slow)
            hold(2)
            let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'"))
            XCTAssertTrue(tokens.firstMatch.waitForExistence(timeout: 4))
            (tokens.allElementsBoundByIndex.first { $0.isHittable } ?? tokens.firstMatch).tap()
            hold(2)
            app.buttons["full-dictionary"].tap()
            hold(2)
            app.buttons["Grammar"].tap()
            hold(2)
            app.buttons["Back to word"].tap()
            hold(1)
            app.buttons["close-preview"].tap()
            hold(1)
            front.swipeUp()
            hold(1)
            onScreen("clip-tools").tap()
            XCTAssertTrue(handsFree.waitForExistence(timeout: 4))
            handsFree.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
        XCTAssertTrue(front.waitForNonExistence(timeout: 180))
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
    }

    private func walkProgress() {
        // The next round opens on its new-word card, which hides the tab bar until its countdown runs out.
        XCTAssertTrue(app.buttons["tab-watch"].waitForExistence(timeout: 20))
        hold(2)

        app.buttons["streak-progress"].tap()
        hold(3)
        app.buttons["progress-cards"].tap()
        hold(2.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'word-'")).firstMatch.tap()
        hold(2.5)
        app.buttons["open-dictionary"].tap()
        hold(2.5)
        let handle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.38))
        handle.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        hold(1.5)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        hold(1)
        app.buttons["close-progress"].tap()
        hold(1)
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
