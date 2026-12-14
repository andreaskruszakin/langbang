import XCTest

/// Walks the study flow with real taps: a whole round from its first card to its round end, the
/// subtitle modes, the dictionary, and Your words. Onboarding has its own tests.
final class CoreLoopUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// One round from end to end as the app starts, hands-free on: the cards, then each bang plays
    /// twice and the next comes with nobody touching the phone, five tests answered, and the round
    /// end counting down into the next round's card by itself.
    func testAWholeRound() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7"]
        app.launch()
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
        // Hands-free: the round end counts down and the next round starts without "Next word".
        XCTAssertTrue(roundEnd.waitForNonExistence(timeout: 20), "The round end never moved on by itself")
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5)
            || front.waitForExistence(timeout: 5))
    }

    /// Hands-free starts on, so the first bang moves on by itself; turned off in the More sheet, the
    /// bang in front repeats and waits for a swipe.
    func testHandsFreeStartsOnAndMoreTurnsItOff() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 5))
        let first = active.label
        func other(than label: String) -> XCUIElement {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'active-clip' AND label != %@", label)).firstMatch
        }
        XCTAssertTrue(other(than: first).waitForExistence(timeout: 20), "The first bang never moved on by itself")

        openMore(app)
        let handsFree = app.switches["more-hands-free"]
        XCTAssertTrue(handsFree.waitForExistence(timeout: 3))
        XCTAssertEqual(handsFree.value as? String, "1", "Hands-free should start on")
        // The switch itself sits at the row's right end.
        handsFree.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(handsFree.value as? String, "0")
        app.swipeDown(velocity: .fast)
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
        let parts = ["Hands-free is on", "Turn it off"].map { NSPredicate(format: "label CONTAINS %@", $0) }
        let notice = app.descendants(matching: .any).matching(NSCompoundPredicate(andPredicateWithSubpredicates:
            [NSPredicate(format: "identifier == 'notice'")] + parts)).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "The first bang didn't explain hands-free")
    }

    /// Banger is a double tap on the clip: it turns Banger on, says so and pops the Bang mark, and
    /// leaves the clip playing. One tap still pauses.
    func testADoubleTapIsABangerAndOneTapPauses() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip"]
        app.launch()
        let active = app.descendants(matching: .any)["active-clip"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 5))
        let banger = onScreen(app, "banger")
        XCTAssertEqual(banger.label, "Banger")
        // Clear of the day banner and the first notice, which share the top of the screen.
        XCTAssertTrue(app.descendants(matching: .any)["notice"].firstMatch.waitForNonExistence(timeout: 14))

        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap()
        let said = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'notice' AND label CONTAINS 'Banger'")).firstMatch
        XCTAssertTrue(said.waitForExistence(timeout: 3), "A double tap didn't say Banger")
        XCTAssertEqual(onScreen(app, "banger").label, "Banger, pressed")
        let paused = app.descendants(matching: .any)["clip-paused"].firstMatch
        XCTAssertFalse(paused.exists, "The double tap left the clip paused")

        // A second double tap never turns it off.
        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap()
        XCTAssertEqual(onScreen(app, "banger").label, "Banger, pressed")
        XCTAssertFalse(paused.exists)

        // Well past the double-tap window, one tap pauses.
        Thread.sleep(forTimeInterval: 0.5)
        active.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        XCTAssertTrue(paused.waitForExistence(timeout: 2), "One tap didn't pause the clip")
    }

    /// The words seen count sits at the end of the level row, and counts the first clip's words.
    func testWordsSeenAtTheEndOfTheLevelRow() {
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
    }

    /// EXP arrives at the level: a "+10 EXP" chip hangs just under the level row, clear of the words
    /// seen count, and the level's EXP is up by ten once the chip has gone in.
    /// LANGBANG_STILLS, when set, gets a still of the chip out.
    func testExpArrivesBesideTheLevelPill() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food,anime", "-jump", "clip"]
        app.launch()
        let chip = app.descendants(matching: .any)["exp-pop"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 30), "No EXP chip")
        // The chip is out for under a second, so read it before anything else.
        let label = chip.label
        let frame = chip.frame
        let level = app.buttons["level-pill"]
        let seen = app.buttons["words-seen"]
        XCTAssertEqual(label, "Plus 10 EXP")
        XCTAssertGreaterThan(frame.minY, level.frame.midY, "The chip covers the level")
        XCTAssertLessThan(frame.maxY, level.frame.maxY + 40, "The chip isn't at the level row")
        XCTAssertFalse(frame.intersects(seen.frame), "The chip covers the words seen count")
        if let folder = ProcessInfo.processInfo.environment["LANGBANG_STILLS"] {
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("exp-chip.png"))
        }
        let landed = NSPredicate(format: "label ENDSWITH ', 10 EXP'")
        expectation(for: landed, evaluatedWith: level)
        waitForExpectations(timeout: 3)
    }

    func testSubtitleModesFromMore() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05"]
        app.launch()
        // English is on by default, with a short label under each word.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 5))
        openMore(app)
        app.buttons["more-subtitles-off"].tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.staticTexts["Ears only. Brave."].firstMatch.waitForExistence(timeout: 3))
        openMore(app)
        app.buttons["more-subtitles-japanese"].tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForNonExistence(timeout: 3))
    }

    /// A tap on a word opens the dictionary; "I know this word" moves it to the top level.
    func testDictionaryMarksAWordKnown() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05"]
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
        XCTAssertTrue(slow.isSelected, "Slower didn't turn on")
        slow.tap()
        XCTAssertFalse(slow.isSelected, "A second press on Slower didn't turn it off")
    }

    private func percent(_ element: XCUIElement) -> Int {
        Int((element.value as? String ?? "").split(separator: " ").first ?? "") ?? -1
    }

    /// The tools under the dots, then More in them.
    private func openMore(_ app: XCUIApplication) {
        onScreen(app, "clip-tools").tap()
        let more = app.buttons["more"]
        XCTAssertTrue(more.waitForExistence(timeout: 2))
        more.tap()
    }

    /// A control that can show more than once while the deck moves; this is the copy in view.
    private func onScreen(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }
}
