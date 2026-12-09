import XCTest

/// Walks the study flow with real taps: a whole round from its first card to its round end, the
/// subtitle modes, the dictionary, and Your words. Onboarding has its own tests.
final class CoreLoopUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// One round from end to end as the app starts, hands-free off: the cards, each clip repeating
    /// until it has counted and the test swipes on, five tests answered, and the round end waiting
    /// for its button, which hands over to the next round's card.
    func testAWholeRound() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        playPastCards(app)

        // Each clip repeats until a swipe; swipe once it has counted, until the tests take over.
        // The tests page loads below the last clip before it is in front, so go by the clip in front.
        let tests = app.descendants(matching: .any)["test-page"].firstMatch
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        let counted = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'active-clip' AND value == 'counted'")).firstMatch
        var swipes = 0
        while front.exists, swipes < 20 {
            XCTAssertTrue(counted.waitForExistence(timeout: 30), "Clip \(swipes + 1) never counted")
            app.swipeUp()
            swipes += 1
            _ = counted.waitForNonExistence(timeout: 3)
        }
        XCTAssertTrue(tests.waitForExistence(timeout: 5), "No tests after \(swipes) clips")

        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        let pill = app.descendants(matching: .any)["status-pill"].firstMatch
        // The sheet of the test before slides out with its answers disabled; tap the new one.
        let open = app.buttons.matching(NSPredicate(format: "identifier == 'answer-0' AND enabled == true")).firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            // Each test plays its clip, up to 5.2 seconds, before its answers come up.
            XCTAssertTrue(open.waitForExistence(timeout: 12), "No open answer on test \(answered + 1)")
            open.tap()
            // The word's card pops out of the answer with a pill naming its status.
            XCTAssertTrue(pill.waitForExistence(timeout: 3), "No card after test \(answered + 1)")
            answered += 1
            // The next test comes 1.5 seconds after the answer.
            _ = open.waitForNonExistence(timeout: 1)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["round-score"].label.hasSuffix("of \(answered) right"), app.staticTexts["round-score"].label)
        // With hands-free off the round end waits for its button.
        XCTAssertFalse(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 7))
        app.buttons["next-word"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5)
            || app.descendants(matching: .any)["active-clip"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Hands-free starts off; turned on in the More sheet, the clip plays once and the next one
    /// comes by itself.
    func testHandsFreeFromMoreMovesOnByItself() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 5))
        let first = active.label
        onScreen(app, "more").tap()
        let handsFree = app.switches["more-hands-free"]
        XCTAssertTrue(handsFree.waitForExistence(timeout: 3))
        XCTAssertEqual(handsFree.value as? String, "0", "Hands-free should start off")
        // The switch itself sits at the row's right end.
        handsFree.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(handsFree.value as? String, "1")
        app.swipeDown(velocity: .fast)
        let moved = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'active-clip' AND label != %@", first)).firstMatch
        XCTAssertTrue(moved.waitForExistence(timeout: 30), "The clip never moved on by itself")
    }

    /// The words counter sits under the level pill with its name, and counts the first clip's words.
    func testUniqueWordsSeenUnderTheLevel() {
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
        XCTAssertGreaterThan(seen.frame.minY, level.frame.maxY, "The counter is not under the level")
    }

    func testSubtitleModesFromMore() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        // English is on by default, with a short label under each word.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 5))
        onScreen(app, "more").tap()
        app.buttons["more-subtitles-off"].tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.staticTexts["Ears only. Brave."].firstMatch.waitForExistence(timeout: 3))
        onScreen(app, "more").tap()
        app.buttons["more-subtitles-japanese"].tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForNonExistence(timeout: 3))
    }

    /// A tap on a word opens the dictionary; "I know this word" moves it to the top level.
    func testDictionaryMarksAWordKnown() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'"))
        XCTAssertTrue(tokens.firstMatch.waitForExistence(timeout: 5))
        let token = tokens.allElementsBoundByIndex.first { $0.isHittable } ?? tokens.firstMatch
        token.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dictionary"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Kanji"].tap()
        app.buttons["Meaning"].tap()
        let know = app.buttons["know-word"]
        if know.isEnabled { know.tap() }
        XCTAssertEqual(know.label, "You know this one")
    }

    /// The words seen pill opens the Words tab: Your words filters by status, a card deals up large
    /// and opens the dictionary, Settings sits in its header, and the bar reaches Talk and back to
    /// Watch.
    func testWordsTabFiltersAndHoldsSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seedWords", "-jump", "clip"]
        app.launch()
        let seen = app.buttons["words-seen"]
        XCTAssertTrue(seen.waitForExistence(timeout: 5))
        seen.tap()
        XCTAssertTrue(app.descendants(matching: .any)["your-words"].firstMatch.waitForExistence(timeout: 3))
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
        // The dictionary's first tab; the sheet over Words keeps the grid's identifier.
        XCTAssertTrue(app.buttons["Meaning"].waitForExistence(timeout: 3))
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["Meaning"].waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.buttons["open-talk"].exists, "Talk is a tab now, not a header button")
        let settings = app.buttons["open-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        settings.tap()
        XCTAssertTrue(app.buttons["settings-goal"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Talk"].tap()
        XCTAssertTrue(app.buttons["talk-button"].waitForExistence(timeout: 3))
        app.tabBars.buttons["Watch"].tap()
        XCTAssertTrue(seen.waitForExistence(timeout: 3))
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

    /// The bottom row exists once per page in the feed; this is the copy on the page in view.
    private func onScreen(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }
}
