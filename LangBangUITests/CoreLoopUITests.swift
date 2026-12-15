import XCTest

/// Walks the study flow with real taps: a whole round from its first card to its round end, the
/// subtitle modes, the dictionary, and Your words. Onboarding has its own tests.
final class CoreLoopUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testFrostFollowsTheFingerAndClearsOnCancel() {
        checkCancelledSwipe(["-jump", "clip", "-freezeAt", "0.48"])
    }

    func testWideCardFrostRestoresTheLongCaption() {
        checkCancelledSwipe(["-jump", "landscape", "-clipID", "real-15", "-freezeAt", "2.05"])
    }

    func testHoldingTheDeckKeepsAnIntentionalPause() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-reduceMotion", "-traceHaptics"]
        app.launch()
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        let finger = front.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        finger.tap()
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertTrue(paused.waitForExistence(timeout: 3))
        finger.press(forDuration: 0.1, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -62)),
                     withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertTrue(paused.exists)
        XCTAssertFalse(app.staticTexts["haptic-trace"].label.contains("frost"))
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["close-preview"].waitForExistence(timeout: 3))
        app.buttons["Back to clip"].tap()
        XCTAssertTrue(paused.waitForExistence(timeout: 3), "Dismissing a word lost my pause")
        finger.tap()
        XCTAssertTrue(paused.waitForNonExistence(timeout: 3))
    }

    private func checkCancelledSwipe(_ arguments: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-manual", "-traceHaptics"] + arguments
        app.launch()
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        let first = clip.label
        XCTAssertTrue(app.descendants(matching: .any)["day-banner"].firstMatch.waitForNonExistence(timeout: 8))
        let caption = app.staticTexts["english-line"].firstMatch
        let original = caption.frame
        let level = app.buttons["level-pill"]
        let seen = app.buttons["words-seen"]
        let header = level.frame.union(seen.frame)
        let finger = clip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let top = clip.frame.minY
        capture("Before swipe")
        finger.press(forDuration: 0.1, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -68)),
                     withVelocity: .slow, thenHoldForDuration: 1.8)
        XCTAssertEqual(clip.label, first)
        XCTAssertEqual(clip.frame.minY, top, accuracy: 2)
        XCTAssertEqual(caption.frame, original)
        XCTAssertEqual(level.frame.union(seen.frame), header)
        XCTAssertTrue(level.isHittable && seen.isHittable)
        capture("After cancel")
        XCTAssertTrue(app.staticTexts["haptic-trace"].label.contains("frost"))
    }

    func testRoundSummaryAndDictionaryKeepTheClip() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-freezeAt", "0.48"]
        app.launch()
        let hand = app.buttons["hand-card"]
        XCTAssertTrue(hand.waitForExistence(timeout: 5))
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        let first = clip.label
        hand.tap()
        let dictionary = app.buttons["round-dictionary"]
        let ready = dictionary.waitForExistence(timeout: 3)
        capture("Clips left")
        XCTAssertTrue(ready)
        XCTAssertTrue(app.staticTexts["5 questions"].exists)
        dictionary.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dictionary"].firstMatch.waitForExistence(timeout: 4))
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(dictionary.waitForExistence(timeout: 4))
        app.buttons["round-done"].tap()
        XCTAssertTrue(dictionary.waitForNonExistence(timeout: 4))
        XCTAssertEqual(clip.label, first)
    }

    /// One round from end to end as the app starts, hands-free on: the cards, then each bang plays
    /// twice and the next comes with nobody touching the phone, five tests answered, and the round
    /// end counting down into the next round's card by itself.
    func testAWholeRound() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7", "-markRight"]
        app.launch()
        finishRound(app)
    }

    func testFirstRoundFromZero() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-seed", "7", "-markRight"]
        app.launch()
        app.walkOnboarding(level: "level-justMet", reason: "reason-anime", topics: ["anime"], goal: "goal-1")
        XCTAssertEqual(app.staticTexts["card-word"].label, "です")
        capture("First word")
        finishRound(app)
    }

    private func finishRound(_ app: XCUIApplication) {
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        playPastCards(app)

        // Eleven bangs of two to five seconds each, twice each, untouched. The tests page loads below the last
        // bang before it is in front, so go by the bang in front.
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        XCTAssertTrue(front.waitForNonExistence(timeout: 180), "The bangs never reached the tests by themselves")
        let tests = app.descendants(matching: .any)["test-page"].firstMatch
        XCTAssertTrue(tests.waitForExistence(timeout: 5))

        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        // Miss the new word deliberately, then recognise the four familiar words.
        let wrong = app.buttons.matching(NSPredicate(format: "identifier MATCHES 'answer-[0-3]' AND enabled == true")).firstMatch
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        for question in 1...5 {
            let choice = question == 1 ? wrong : right
            XCTAssertTrue(choice.waitForExistence(timeout: 12), "No choice on check \(question)")
            choice.tap()
            let feedback = question == 1 ? "Needs a refresh" : " is "
            let pill = app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier == 'status-pill' AND label CONTAINS %@", feedback)
            ).firstMatch
            XCTAssertTrue(pill.waitForExistence(timeout: 3), "Wrong feedback on check \(question)")
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["round-score"].label, "4 of 5 right")
        XCTAssertFalse(app.buttons["tab-watch"].exists)
        // Hands-free: the round end counts down and the next round starts without "Next word".
        XCTAssertTrue(roundEnd.waitForNonExistence(timeout: 20), "The round end never moved on by itself")
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5)
            || front.waitForExistence(timeout: 5))
    }

    /// Hands-free starts on, so the first bang moves on by itself; turned off under the dots, the
    /// bang in front repeats and waits for a swipe.
    func testHandsFreeStartsOnAndMoreTurnsItOff() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-traceHaptics"]
        app.launch()
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 5))
        let first = active.label
        func other(than label: String) -> XCUIElement {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'active-clip' AND label != %@", label)).firstMatch
        }
        XCTAssertTrue(other(than: first).waitForExistence(timeout: 20), "The first bang never moved on by itself")
        XCTAssertTrue(app.staticTexts["haptic-trace"].label.contains("frost"), "Hands-free skipped the glass cut")

        openTools(app)
        let handsFree = app.switches["more-hands-free"]
        XCTAssertTrue(handsFree.waitForExistence(timeout: 3))
        XCTAssertEqual(handsFree.value as? String, "1", "Hands-free should start on")
        // The switch itself sits at the row's right end.
        handsFree.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(handsFree.waitForNonExistence(timeout: 3))
        openTools(app)
        XCTAssertEqual(handsFree.value as? String, "0")
        app.buttons["clip-tools"].tap()
        XCTAssertTrue(handsFree.waitForNonExistence(timeout: 3))
        let held = active.label
        // Bangs run five seconds at most, so twelve would have moved on twice.
        XCTAssertFalse(other(than: held).waitForExistence(timeout: 12), "The bang moved on with hands-free off")
    }

    /// The first bang says once how hands-free works and where to turn it off.
    func testFirstBangExplainsHandsFree() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        // The label is matched inside the wait: a playing feed slows every query, and a notice read
        // afterwards can be gone already. It waits for the day banner, up for about three seconds.
        let parts = ["Hands-free is on", "twice", "Tap the dots"].map { NSPredicate(format: "label CONTAINS %@", $0) }
        let notice = app.descendants(matching: .any).matching(NSCompoundPredicate(andPredicateWithSubpredicates:
            [NSPredicate(format: "identifier == 'notice'")] + parts)).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "The first bang didn't explain hands-free")
        let frame = notice.frame
        XCTAssertGreaterThanOrEqual(frame.minX, 108, "The tip overlaps the EXP notice")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "First clip with the hands-free tip"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The mark and the button answer a double tap without covering the clip with a notice.
    func testADoubleTapIsABangerAndOneTapPauses() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-traceHaptics"]
        app.launch()
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 5))
        let banger = app.buttons["banger"]
        XCTAssertFalse(banger.exists)
        // Clear of the day banner and the first notice, which share the top of the screen.
        XCTAssertTrue(app.descendants(matching: .any)["notice"].firstMatch.waitForNonExistence(timeout: 14))

        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap()
        let said = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'notice' AND label CONTAINS 'Banger'")).firstMatch
        XCTAssertFalse(said.exists)
        let trace = app.staticTexts["haptic-trace"]
        expectation(for: NSPredicate(format: "label CONTAINS 'likePop@'"), evaluatedWith: trace)
        waitForExpectations(timeout: 3)
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertFalse(paused.exists, "The double tap left the clip paused")

        // A second double tap never turns it off.
        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap()
        XCTAssertFalse(paused.exists)

        openTools(app)
        XCTAssertTrue(banger.isSelected)
        XCTAssertEqual(banger.label, "Unlike clip")
        banger.tap()
        XCTAssertTrue(banger.waitForNonExistence(timeout: 3))
        openTools(app)
        XCTAssertFalse(banger.isSelected)
        XCTAssertEqual(banger.label, "Like clip")
        XCTAssertEqual(trace.label.components(separatedBy: "likePop@").count - 1, 1)
        banger.tap()
        XCTAssertTrue(banger.waitForNonExistence(timeout: 3))
        XCTAssertEqual(trace.label.components(separatedBy: "likePop@").count - 1, 2)
        XCTAssertFalse(paused.exists)
        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        XCTAssertTrue(paused.waitForExistence(timeout: 2), "One tap didn't pause the clip")
    }

    func testStudyBarStaysClearOfControlsAndReturnsToTheClip() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05", "-reduceMotion"]
        app.launch()
        let watch = app.buttons["tab-watch"]
        let talk = app.buttons["tab-talk"]
        let settings = app.buttons["tab-settings"]
        XCTAssertTrue(watch.waitForExistence(timeout: 5))
        XCTAssertTrue(watch.isSelected)
        for tab in [watch, talk, settings] {
            XCTAssertGreaterThanOrEqual(tab.frame.height, 44)
            XCTAssertTrue(tab.isHittable)
        }
        XCTAssertLessThan(watch.frame.midX, talk.frame.midX)
        XCTAssertLessThan(talk.frame.midX, settings.frame.midX)
        let hand = app.buttons["hand-card"].frame
        let tools = app.buttons["clip-tools"]
        XCTAssertEqual(tools.frame.width, 100, accuracy: 1)
        XCTAssertEqual(tools.frame.height, 62, accuracy: 1)
        // Measure against the tab, since the stamp's tilted artwork extends past the card face.
        XCTAssertEqual(watch.frame.minY - tools.frame.maxY, 15, accuracy: 1)
        XCTAssertEqual(tools.frame.minX - hand.maxX, 12, accuracy: 1)
        XCTAssertLessThanOrEqual(hand.maxY, watch.frame.minY)
        for edge in [0.1, 0.9] {
            tools.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["rail-replay"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.buttons["banger"].isSelected)
            tools.tap()
            XCTAssertTrue(app.buttons["rail-replay"].waitForNonExistence(timeout: 3))
        }
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        let first = clip.label
        settings.tap()
        XCTAssertTrue(app.buttons["settings-goal"].waitForExistence(timeout: 4))
        XCTAssertTrue(settings.isSelected)
        talk.tap()
        let call = app.buttons["talk-button"]
        XCTAssertTrue(call.waitForExistence(timeout: 4))
        XCTAssertTrue(talk.isSelected)
        XCTAssertLessThanOrEqual(call.frame.maxY, talk.frame.minY)
        watch.tap()
        XCTAssertTrue(clip.waitForExistence(timeout: 4))
        XCTAssertEqual(clip.label, first)
        XCTAssertTrue(watch.isSelected)
    }

    func testPauseSurvivesTheCardsDrawer() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual"]
        app.launch()
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        let first = clip.label
        let picture = clip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        picture.tap()
        XCTAssertTrue(paused.waitForExistence(timeout: 3))
        app.buttons["words-seen"].tap()
        XCTAssertTrue(app.staticTexts["words-count"].waitForExistence(timeout: 4))
        app.buttons["close-words"].tap()
        XCTAssertTrue(app.staticTexts["words-count"].waitForNonExistence(timeout: 4))
        XCTAssertTrue(clip.waitForExistence(timeout: 4))
        XCTAssertEqual(clip.label, first)
        XCTAssertTrue(paused.exists, "Returning to Watch overrode the learner's pause")
        picture.tap()
        XCTAssertTrue(paused.waitForNonExistence(timeout: 3))
    }

    func testEarlierWordJoinsThisRoundAndReturnsWithoutGivingAwayTheAnswer() {
        let app = XCUIApplication()
        let base = ["-reset", "-muted", "-topics", "food", "-manual", "-afterIntro", "-traceHaptics"]
        app.launchArguments = base + ["-jump", "clip"]
        app.launch()
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 6))
        clip.swipeUp()
        let trace = app.staticTexts["haptic-trace"]
        expectation(for: NSPredicate(format: "label CONTAINS 'comeback@'"), evaluatedWith: trace)
        waitForExpectations(timeout: 10)
        XCTAssertEqual(app.staticTexts["english-line"].firstMatch.label, "It's delicious.")
        for id in ["desu", "oishii"] {
            app.buttons["token-\(id)"].firstMatch.tap()
            let close = app.buttons["close-preview"]
            XCTAssertTrue(close.waitForExistence(timeout: 4))
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 4))
        }
        XCTAssertEqual(trace.label.components(separatedBy: "comeback@").count - 1, 1)

        app.launchArguments = base + ["-jump", "tests", "-markRight", "-reduceMotion", "-seed", "7"]
        app.launch()
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10))
        right.tap()
        expectation(for: NSPredicate(format: "label CONTAINS 'です'"), evaluatedWith: app.staticTexts["test-question"])
        waitForExpectations(timeout: 12)
        XCTAssertFalse(app.staticTexts["english-line"].exists)
        XCTAssertFalse(trace.label.contains("comeback@"))
        let result = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'status-pill' AND label CONTAINS 'You remembered です'")
        ).firstMatch
        XCTAssertFalse(result.exists)
        right.tap()
        XCTAssertTrue(result.waitForExistence(timeout: 3))
    }

    func testNextVideoIsReadyBeforeTheSwipeFinishes() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-traceHaptics"]
        app.launch()
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 6))
        let trace = app.staticTexts["haptic-trace"]
        for _ in 0..<3 {
            let old = front.label
            front.swipeUp()
            let next = app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier == 'active-clip' AND label != %@", old)
            ).firstMatch
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            let id = next.label
            let events = trace.label.split(separator: " ")
            let ready = try XCTUnwrap(events.firstIndex { $0.hasPrefix("display:\(id)@") }, "\(events)")
            let promoted = try XCTUnwrap(events.firstIndex { $0.hasPrefix("front:\(id)@") })
            XCTAssertLessThan(ready, promoted, "\(events)")
            XCTAssertEqual(events.filter { $0.hasPrefix("display:\(id)@") }.count, 1, "Layer replaced on promotion")
        }
        let log = XCTAttachment(string: trace.label)
        log.name = "Deck readiness"
        log.lifetime = .keepAlways
        add(log)
    }

    func testAnEarlySwipePutsTheClipBackWithoutGivingCredit() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-freezeAt", "0.1", "-traceHaptics"]
        app.launch()
        let clip = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        let first = clip.label
        let hand = app.buttons["hand-card"]
        XCTAssertTrue(hand.label.contains("10 clips left"), hand.label)
        clip.swipeUp()
        let next = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'active-clip' AND label != %@", first)
        ).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 4))
        XCTAssertTrue(hand.label.contains("10 clips left"), "The skipped clip should still be in the deck")
        XCTAssertTrue(app.buttons["level-pill"].label.hasSuffix(", 0 EXP"))
        let second = next.label
        let picture = next.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        picture.tap()
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertTrue(paused.waitForExistence(timeout: 3))
        let dots = hand.value as? String
        let seen = app.buttons["words-seen"].label
        let level = app.buttons["level-pill"].label
        picture.press(forDuration: 0.1, thenDragTo: picture.withOffset(CGVector(dx: 0, dy: 65)),
                      withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertTrue(paused.exists)
        XCTAssertEqual(clip.label, second)
        next.swipeDown()
        let previous = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'active-clip' AND label == %@", first)
        ).firstMatch
        XCTAssertTrue(previous.waitForExistence(timeout: 4))
        let trace = app.staticTexts["haptic-trace"]
        expectation(for: NSPredicate(format: "label CONTAINS 'historyReachedThreshold'"), evaluatedWith: trace)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(trace.label.contains("reverseFrost"), trace.label)
        XCTAssertEqual(previous.value as? String, "not counted")
        XCTAssertEqual(hand.value as? String, dots)
        XCTAssertEqual(app.buttons["words-seen"].label, seen)
        XCTAssertEqual(app.buttons["level-pill"].label, level)
        XCTAssertTrue(hand.label.contains("10 clips left"), hand.label)
        previous.swipeUp()
        XCTAssertTrue(next.waitForExistence(timeout: 4))
        XCTAssertEqual(next.label, second)
        XCTAssertTrue(hand.label.contains("10 clips left"), "Revisiting a clip changed the queue")
    }

    func testLongLandscapeTranslationClearsScrubber() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "landscape",
                               "-clipID", "real-15", "-freezeAt", "2.05"]
        app.launch()
        let caption = app.staticTexts["english-line"].firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 5))
        let line = app.descendants(matching: .any)["clip-progress"].firstMatch
        XCTAssertGreaterThan(caption.frame.height, 28, "The translation needs multiple lines")
        XCTAssertLessThanOrEqual(caption.frame.maxY, line.frame.minY)
        XCTAssertLessThanOrEqual(line.frame.maxY, app.buttons["hand-card"].frame.minY)
    }

    /// A clip updates the count between level and streak without moving either target.
    func testWordsSeenBetweenLevelAndStreak() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        let counted = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'active-clip' AND value == 'counted'")).firstMatch
        XCTAssertTrue(counted.waitForExistence(timeout: 30), "The first clip never counted")
        let seen = app.buttons["words-seen"]
        let level = app.buttons["level-pill"]
        XCTAssertTrue(seen.label.contains("unique words seen"), seen.label)
        XCTAssertGreaterThan(Int(seen.label.prefix { $0.isNumber }) ?? 0, 0, seen.label)
        XCTAssertGreaterThanOrEqual(seen.frame.minX, level.frame.maxX, "The count is not after the level")
        XCTAssertEqual(seen.frame.midY, level.frame.midY, accuracy: 2, "The count is not on the level's row")
        let streak = app.buttons["streak-progress"]
        XCTAssertGreaterThanOrEqual(streak.frame.minX, seen.frame.maxX)
        XCTAssertEqual(streak.value as? String, "One day")
    }

    /// The gain replaces the level label in place, clear of both video and word count.
    func testExpArrivesBesideTheLevelPill() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food,anime", "-jump", "clip", "-manual"]
        app.launch()
        // Read one accessibility tree per attempt. A separate wait and frame query can miss
        // the transient chip even when the first query saw it.
        func chip(in element: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if element.identifier == "exp-pop" { return element }
            for child in element.children {
                if let found = chip(in: child) { return found }
            }
            return nil
        }
        var found: XCUIElementSnapshot?
        let visible = NSPredicate { _, _ in
            guard let tree = try? app.snapshot() else { return false }
            found = chip(in: tree)
            return found != nil
        }
        let wait = XCTNSPredicateExpectation(predicate: visible, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 15), .completed)
        capture("EXP")
        guard let snapshot = found else { return XCTFail("No EXP chip snapshot") }
        let label = snapshot.label
        let frame = snapshot.frame
        let level = app.buttons["level-pill"]
        let seen = app.buttons["words-seen"]
        XCTAssertEqual(label, "Plus 10 EXP")
        XCTAssertEqual(frame.midY, level.frame.midY, accuracy: 2)
        XCTAssertLessThanOrEqual(frame.maxY, level.frame.maxY)
        XCTAssertFalse(frame.intersects(seen.frame), "The chip covers the words seen count")
        if let folder = ProcessInfo.processInfo.environment["LANGBANG_STILLS"] {
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("exp-chip.png"))
        }
        let landed = NSPredicate(format: "label ENDSWITH ', 10 EXP'")
        expectation(for: landed, evaluatedWith: level)
        waitForExpectations(timeout: 3)
    }

    func testReplayDoesNotFillASecondDot() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-traceHaptics"]
        app.launch()
        let hand = app.buttons["hand-card"]
        let counted = NSPredicate(format: "value == '1 clip with this word'")
        expectation(for: counted, evaluatedWith: hand)
        waitForExpectations(timeout: 12)
        app.buttons["clip-tools"].tap()
        let replay = app.buttons["rail-replay"]
        XCTAssertTrue(replay.waitForExistence(timeout: 3))
        replay.tap()
        // The final 20% of the first clip lasts just 400ms. Check the player's event instead.
        expectation(for: NSPredicate(format: "label CONTAINS 'replayReachedThreshold'"),
                    evaluatedWith: app.staticTexts["haptic-trace"])
        waitForExpectations(timeout: 10)
        XCTAssertEqual(hand.value as? String, "1 clip with this word")
        let events = app.staticTexts["haptic-trace"].label.split(separator: " ")
        XCTAssertEqual(events.filter { $0.hasPrefix("dotLaunch@") }.count, 1)
        XCTAssertEqual(events.filter { $0.hasPrefix("dotLanded@") }.count, 1)
        XCTAssertTrue(app.buttons["level-pill"].label.hasSuffix(", 10 EXP"))
    }

    func testSubtitleModesFromTools() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05"]
        app.launch()
        // English is on by default, with a short label under each word.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 5))
        openTools(app)
        app.buttons["more-subtitles-off"].tap()
        XCTAssertTrue(app.buttons["rail-replay"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Ears only. Brave."].firstMatch.waitForExistence(timeout: 3))
        openTools(app)
        app.buttons["more-subtitles-japanese"].tap()
        XCTAssertTrue(app.buttons["rail-replay"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForNonExistence(timeout: 3))
    }

    func testToolsKeepTheClipPausedThroughAReport() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-manual", "-reduceMotion"]
        app.launch()
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 6))
        front.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.38)).tap()
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertTrue(paused.waitForExistence(timeout: 3))
        openTools(app)
        XCTAssertFalse(app.buttons["more"].exists)
        XCTAssertFalse(app.buttons["tools-topics"].exists)
        XCTAssertTrue(app.buttons["rail-share"].isHittable)
        for id in ["rail-replay", "rail-slow", "more-subtitles-both", "more-subtitles-japanese",
                   "more-subtitles-off", "banger", "rail-share", "more-report"] {
            XCTAssertGreaterThanOrEqual(app.buttons[id].frame.width, 44, id)
            XCTAssertGreaterThanOrEqual(app.buttons[id].frame.height, 44, id)
        }
        app.buttons["more-report"].tap()
        app.buttons["report-back"].tap()
        app.buttons["more-report"].tap()
        app.buttons["report-Wrong subtitle"].tap()
        XCTAssertEqual(app.staticTexts["report-title"].label, "Saved on this phone.")
        app.buttons["report-back"].tap()
        XCTAssertTrue(app.buttons["report-back"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(paused.exists)
    }

    // A full-height white card and an undecoded video both passed the label checks.
    private func speakerBrightness() throws -> Int {
        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        // Below the day banner, above the tallest row of subtitles.
        let top = try XCTUnwrap(image.cropping(to: CGRect(x: 0, y: image.height / 4,
                                                         width: image.width, height: image.height / 8)))
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                                             bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(),
                                             bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.interpolationQuality = .high
        context.draw(top, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Int(try XCTUnwrap(context.data).load(as: UInt8.self))
    }

    func testPreviewFollowsTheSpokenFormAndKeepsTheClip() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "landscape",
                               "-clipID", "real-1", "-freezeAt", "2.05", "-manual"]
        app.launch()
        let token = app.buttons["token-oishii"].firstMatch
        XCTAssertTrue(token.waitForExistence(timeout: 6))
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        let clip = active.label
        capture("Rice ball subtitle")
        let brightness = try speakerBrightness()
        XCTAssertGreaterThan(brightness, 55)
        token.tap()
        let word = app.staticTexts["spoken-word"]
        XCTAssertTrue(word.waitForExistence(timeout: 4))
        XCTAssertEqual(word.label, "美味しそうな")
        XCTAssertEqual(app.staticTexts["spoken-meaning"].label, "tasty-looking")
        XCTAssertFalse(app.buttons["Kanji"].exists)
        XCTAssertFalse(token.exists)
        XCTAssertEqual(word.frame.midX, app.frame.midX, accuracy: 2)
        capture("Expanded subtitle")
        XCTAssertEqual(try speakerBrightness(), brightness, accuracy: 30)
        XCTAssertTrue(app.staticTexts["美味しい means \"tasty\". Here, そうな tells you how it looks."].exists)
        word.swipeLeft()
        XCTAssertEqual(word.label, "塩むすび")
        XCTAssertEqual(app.staticTexts["spoken-meaning"].label, "salt rice ball")
        app.buttons["Previous word"].tap()
        XCTAssertEqual(word.label, "美味しそうな")
        word.swipeRight()
        XCTAssertEqual(word.label, "最高に")
        XCTAssertFalse(app.buttons["Previous word"].isEnabled)
        app.buttons["Next word"].tap()
        XCTAssertEqual(word.label, "美味しそうな")
        active.swipeUp()
        XCTAssertEqual(active.label, clip)
        word.swipeDown()
        XCTAssertTrue(token.waitForExistence(timeout: 3))
        app.buttons["token-yo"].firstMatch.tap()
        XCTAssertEqual(word.label, "よ")
        XCTAssertFalse(app.buttons["Next word"].isEnabled, "Punctuation isn't a word")
        app.buttons["close-preview"].tap()
        XCTAssertTrue(token.waitForExistence(timeout: 3))
        XCTAssertEqual(active.label, clip)
    }

    func testWordDismissalResumesAPlayingClip() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "landscape",
                               "-clipID", "real-15", "-manual"]
        app.launch()
        let token = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).firstMatch
        XCTAssertTrue(token.waitForExistence(timeout: 6))
        token.tap()
        let done = app.buttons["close-preview"]
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        capture("Wide clip lookup")
        done.tap()
        let progress = app.descendants(matching: .any)["clip-progress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 3))
        let position = progress.value as? String
        XCTAssertNotNil(position)
        let moving = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let current = progress.value as? String else { return false }
            return current != position
        }, object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [moving], timeout: 3), .completed)
    }

    /// The preview leads to the full entry and its "I know this word" action.
    func testDictionaryMarksAWordKnown() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05"]
        app.launch()
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        let frame = front.frame
        let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'"))
        XCTAssertTrue(tokens.firstMatch.waitForExistence(timeout: 5))
        let token = tokens.allElementsBoundByIndex.first { $0.isHittable } ?? tokens.firstMatch
        token.tap()
        let details = app.buttons["full-dictionary"]
        XCTAssertTrue(details.waitForExistence(timeout: 3))
        let spoken = app.staticTexts["spoken-word"].label
        let done = app.buttons["close-preview"].frame
        details.tap()
        let dictionary = app.descendants(matching: .any)["dictionary"].firstMatch
        XCTAssertTrue(dictionary.waitForExistence(timeout: 3))
        let entry = dictionary.scrollViews.firstMatch
        XCTAssertEqual(entry.frame.maxY, frame.maxY - 10, accuracy: 2)
        // The clip's accessibility frame includes the uncropped sides of the movie.
        XCTAssertEqual(entry.frame.minX, app.frame.minX + 20, accuracy: 2)
        XCTAssertEqual(entry.frame.maxX, app.frame.maxX - 20, accuracy: 2)
        XCTAssertTrue(frame.contains(app.buttons["Back to word"].frame))
        app.buttons["Kanji"].tap()
        app.buttons["Meaning"].tap()
        let know = app.buttons["know-word"]
        if know.isEnabled { know.tap() }
        XCTAssertEqual(know.label, "You know this one")
        app.buttons["Back to word"].tap()
        XCTAssertTrue(details.waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["spoken-word"].label, spoken)
        XCTAssertEqual(app.buttons["close-preview"].frame, done)
        app.buttons["close-preview"].tap()
        XCTAssertTrue(tokens.firstMatch.waitForExistence(timeout: 3))
    }

    /// The grid and dictionary share a paused visit, even when the learner opens a filter.
    func testCardsDrawerFiltersAndOpensDictionary() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seedWords", "-jump", "clip"]
        app.launch()
        let seen = app.buttons["words-seen"]
        XCTAssertTrue(seen.waitForExistence(timeout: 5))
        // On day one the streak covers the count while it is already in the accessibility tree.
        let banner = app.descendants(matching: .any)["day-banner"].firstMatch
        XCTAssertTrue(banner.waitForNonExistence(timeout: 8))
        XCTAssertTrue(seen.isHittable)
        seen.tap()
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 4))
        let count = app.staticTexts["words-count"]
        XCTAssertTrue(count.label.contains("collected"), count.label)
        let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'word-'"))
        // The grid deals itself in, 45ms apart; count once the six seeded cards are down.
        XCTAssertTrue(settles(cards) { $0 >= 6 }, "The grid never dealt")
        let all = cards.count
        XCTAssertGreaterThan(all, 0)
        app.buttons["filter-Rare"].tap()
        XCTAssertTrue(settles(cards) { $0 < all }, "Rare shows every word")
        let top = cards.count
        app.buttons["filter-All"].tap()
        // The grid is lazy, so All shows more cards than Rare, not always the first count.
        XCTAssertTrue(settles(cards) { $0 > top }, "All shows no more than Rare")
        cards.firstMatch.tap()
        let dictionary = app.buttons["open-dictionary"]
        XCTAssertTrue(dictionary.waitForExistence(timeout: 3), "The card never dealt up")
        dictionary.tap()
        XCTAssertTrue(app.buttons["Meaning"].waitForExistence(timeout: 3))
        let handle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.38))
        handle.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(app.buttons["Meaning"].waitForNonExistence(timeout: 3))
        app.buttons["close-words"].tap()
        XCTAssertTrue(count.waitForNonExistence(timeout: 3))
        XCTAssertTrue(seen.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["tab-watch"].isSelected)
    }

    /// Waits for a filtered grid to hold the count it should, so the next tap lands on settled cards.
    private func settles(_ query: XCUIElementQuery, _ holds: @escaping (Int) -> Bool) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in holds(query.count) }, object: nil)
        return XCTWaiter.wait(for: [done], timeout: 3) == .completed
    }

    /// Taps "Play the clip" until every card of the opening clip is done.
    private func playPastCards(_ app: XCUIApplication) {
        let play = app.buttons["play-clip"]
        var taps = 0
        while play.waitForExistence(timeout: 1.5), taps < 6 {
            play.tap()
            taps += 1
        }
        XCTAssertFalse(app.descendants(matching: .any)["new-word-card"].firstMatch.exists)
    }

    /// A drag along the progress line moves the playhead to the finger and holds it there while the
    /// clip is paused. Slower turns off on a second press.
    func testTheLineScrubsAndSlowerTurnsOff() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "0.2"]
        app.launch()
        let lines = app.descendants(matching: .any).matching(identifier: "clip-progress")
        XCTAssertTrue(lines.firstMatch.waitForExistence(timeout: 5))
        let line = lines.allElementsBoundByIndex.first { $0.isHittable } ?? lines.firstMatch
        let before = percent(line)
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: line.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        let after = percent(line)
        XCTAssertGreaterThan(after, before + 30, "The drag didn't move the playhead (\(before)% to \(after)%)")
        XCTAssert((80...95).contains(after), "The playhead isn't under the finger: \(after)%")

        onScreen(app, "clip-tools").tap()
        let slow = app.buttons["rail-slow"]
        XCTAssertTrue(slow.waitForExistence(timeout: 2))
        slow.tap()
        XCTAssertTrue(slow.waitForNonExistence(timeout: 3))
        XCTAssertEqual(percent(line), after, accuracy: 1)
        openTools(app)
        XCTAssertTrue(slow.isSelected, "Slower didn't turn on")
        slow.tap()
        XCTAssertTrue(slow.waitForNonExistence(timeout: 3))
        openTools(app)
        XCTAssertFalse(slow.isSelected, "A second press on Slower didn't turn it off")
    }

    private func percent(_ element: XCUIElement) -> Int {
        Int((element.value as? String ?? "").split(separator: " ").first ?? "") ?? -1
    }

    private func openTools(_ app: XCUIApplication) {
        onScreen(app, "clip-tools").tap()
        XCTAssertTrue(app.buttons["rail-replay"].waitForExistence(timeout: 3))
    }

    /// A control that can show more than once while the deck moves; this is the copy in view.
    private func onScreen(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }
}
