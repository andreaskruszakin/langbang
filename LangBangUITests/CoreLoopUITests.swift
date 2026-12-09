import XCTest

/// Walks the study flow with real taps: onboarding with the placement test, a whole round from
/// its first card to its round end, the subtitle modes, the dictionary, and Your words.
final class CoreLoopUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testOnboardingLeadsToFeed() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.buttons["get-started"].tap()
        // Only live languages can be picked.
        XCTAssertFalse(app.buttons["language-ko"].isEnabled)
        app.buttons["continue"].tap()
        XCTAssertFalse(app.buttons["continue"].isEnabled)
        app.buttons["level-new"].tap()
        app.buttons["continue"].tap()
        // The placement test asks its first word; skipping takes the default from study.json.
        XCTAssertTrue(app.staticTexts["placement-question"].waitForExistence(timeout: 3))
        app.buttons["skip-placement"].tap()
        // "Just because" picks no topics, so the topic step starts empty.
        XCTAssertTrue(app.buttons["reason-curious"].waitForExistence(timeout: 3))
        app.buttons["reason-curious"].tap()
        app.buttons["continue"].tap()
        XCTAssertFalse(app.buttons["continue"].isEnabled)
        app.buttons["topic-food"].tap()
        app.buttons["continue"].tap()
        app.buttons["continue"].tap()
        app.buttons["commit"].tap()
        app.buttons["skip-reminder"].tap()
        app.buttons["try-word"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["try-card"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["start"].tap()

        // The round opens on a new word's card, numbered one.
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["card-number"].label, "No. 1")
        playPastCards(app)
        // "Brand new" turns the English line on.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 5))
    }

    /// One round from end to end with hands-free on: the cards, the clips playing on by themselves,
    /// five tests answered, and the round end handing over to the next round's card.
    func testAWholeRound() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seed", "7"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        playPastCards(app)

        // Eleven clips play through, a few seconds each, and the tests take over.
        XCTAssertTrue(app.descendants(matching: .any)["test-page"].firstMatch.waitForExistence(timeout: 150))
        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            let first = app.buttons["answer-0"]
            XCTAssertTrue(first.waitForExistence(timeout: 5))
            first.tap()
            let result = app.descendants(matching: .any)["test-result"].firstMatch
            XCTAssertTrue(result.waitForExistence(timeout: 2))
            answered += 1
            // The next test comes 1.5 seconds after the answer.
            _ = result.waitForNonExistence(timeout: 4)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["round-score"].label.hasSuffix("of \(answered) right"), app.staticTexts["round-score"].label)
        app.buttons["next-word"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5)
            || app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).firstMatch.waitForExistence(timeout: 5))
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

    /// Your words opens from the words seen pill, filters by level, and holds Talk and Settings.
    func testYourWordsFiltersAndOpensTalk() {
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
        let all = cards.count
        XCTAssertGreaterThan(all, 0)
        app.buttons["filter-Top level"].tap()
        XCTAssertLessThan(cards.count, all)
        app.buttons["filter-All"].tap()
        cards.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dictionary"].firstMatch.waitForExistence(timeout: 3))
        app.swipeDown(velocity: .fast)
        app.buttons["open-talk"].tap()
        XCTAssertTrue(app.buttons["talk-button"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["close-words"].tap()
        XCTAssertTrue(seen.waitForExistence(timeout: 3))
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
