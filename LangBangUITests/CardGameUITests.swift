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

    /// The card lands face down and has turned face up about 700ms later: a 90ms beat and the 620ms
    /// turn. A test can't watch a turn that short, so it reads the trace the card leaves: the whoosh of
    /// the deal, the landing, no tick (it was never turned onto its back, so it landed face down), the
    /// thud halfway round, and the face coming up.
    func testCardLandsFaceDownThenTurns() {
        let app = launch([])
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6), "The card never turned face up")
        let trace = traced(app)
        XCTAssertEqual(Array(trace.map(\.name).prefix(4)), ["whoosh", "landed", "thud", "faceUp"], "\(trace)")
        let turn = trace[3].at - trace[1].at
        XCTAssertEqual(Double(turn), 90 + 620, accuracy: 120, "Face up \(turn)ms after it landed")
    }

    /// On a first launch the "Day one" banner waits while the new-word card has the stage and drops
    /// in once the clip plays. The card sits clear of the words counter, at least 12pt under it.
    func testDayBannerWaitsForTheClipAndTheCardClearsTheCounter() {
        let app = launch([])
        let stage = card(app, "face up")
        XCTAssertTrue(stage.waitForExistence(timeout: 6), "The card never turned face up")
        let banner = app.descendants(matching: .any)["day-banner"]
        XCTAssertFalse(banner.exists, "The day banner showed over the card")
        let seen = app.buttons["words-seen"]
        // The element's frame takes in the hidden white flash, 20pt past the card on every side.
        let face = stage.frame.insetBy(dx: 20, dy: 20)
        XCTAssertFalse(face.intersects(seen.frame), "Card \(face) under counter \(seen.frame)")
        XCTAssertGreaterThanOrEqual(face.minY - seen.frame.maxY, 12, "Card \(face), counter \(seen.frame)")
        app.buttons["play-clip"].tap()
        XCTAssertTrue(banner.waitForExistence(timeout: 6), "The day banner never came once the clip played")
    }

    /// The hear button sits in the card's right half, inside its edge. The drawing fills the left
    /// half, and the button once sat on top of it, where its icon could not be read.
    func testHearButtonSitsClearOfTheDrawing() {
        let app = launch([])
        let stage = card(app, "face up")
        XCTAssertTrue(stage.waitForExistence(timeout: 6), "The card never turned face up")
        let hear = app.buttons["hear-it"]
        XCTAssertTrue(hear.waitForExistence(timeout: 3), "The card has no hear button")
        // The element's frame takes in the hidden white flash, 20pt past the card on every side.
        let face = stage.frame.insetBy(dx: 20, dy: 20)
        XCTAssertGreaterThan(hear.frame.minX, face.midX, "Hear button \(hear.frame) over the drawing, card \(face)")
        XCTAssertLessThanOrEqual(hear.frame.maxX, face.maxX - 8, "Hear button \(hear.frame) off the card \(face)")
    }

    /// A finger carries the card and lets go: it leaves the table (the tick), follows the finger most
    /// of the 150pt the finger went, comes back to where it rested, and is still face up, since a
    /// drag is not a tap.
    func testAFingerCarriesTheCardAndItComesHome() throws {
        let app = launch([])
        let stage = card(app, "face up")
        XCTAssertTrue(stage.waitForExistence(timeout: 6), "The card never turned face up")
        let rest = stage.frame
        let from = stage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        from.press(forDuration: 0.2, thenDragTo: from.withOffset(CGVector(dx: 90, dy: -120)),
                   withVelocity: .slow, thenHoldForDuration: 1)
        let names = traced(app).map(\.name)
        let picked = try XCTUnwrap(names.firstIndex(of: "tick"), "The card was never picked up: \(names)")
        let dropped = try XCTUnwrap(names.firstIndex(of: "dropped"), "The card was never let go: \(names)")
        XCTAssertLessThan(picked, dropped, "\(names)")
        let carried = names.compactMap { $0.hasPrefix("carried") ? Int($0.dropFirst(7)) : nil }.first
        XCTAssertGreaterThan(try XCTUnwrap(carried, "\(names)"), 120, "The card did not follow the finger")
        let home = NSPredicate { _, _ in abs(stage.frame.midX - rest.midX) < 2 && abs(stage.frame.midY - rest.midY) < 2 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: home, object: nil)], timeout: 3),
                       .completed, "The card rests at \(stage.frame), not \(rest)")
        XCTAssertTrue(card(app, "face up").exists, "Carrying the card turned it over")
    }

    /// The card says its word in Japanese and then its meaning in English, from the recordings in the
    /// app, when it lands and again on the hear button. The dictionary's hear button does the same.
    func testHearSaysTheWordThenItsMeaning() throws {
        var app = launch([])
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6), "The card never turned face up")
        try assertSaid(app, times: 1, "on landing")
        app.buttons["hear-it"].tap()
        try assertSaid(app, times: 2, "on the card's hear button")
        app.terminate()

        app = launch(["-jump", "clip", "-freezeAt", "2.05"])
        let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'"))
        XCTAssertTrue(tokens.firstMatch.waitForExistence(timeout: 6))
        (tokens.allElementsBoundByIndex.first { $0.isHittable } ?? tokens.firstMatch).tap()
        let hear = app.buttons["dictionary-hear"]
        XCTAssertTrue(hear.waitForExistence(timeout: 3), "The dictionary has no hear button")
        hear.tap()
        try assertSaid(app, times: 1, "in the dictionary")
    }

    /// A check asks what a word means, so its subtitle shows no English: no meaning under any word,
    /// even with every row on, and no English line.
    func testACheckShowsNoEnglish() {
        let app = launch(["-jump", "tests", "-markRight", "-reduceMotion"])
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10), "No answers after the clip")
        // The clip page before the checks stays loaded above it, so only words on screen count.
        let screen = app.windows.firstMatch.frame
        let tokens = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'token-'"))
            .allElementsBoundByIndex.filter { screen.intersects($0.frame) }
        XCTAssertGreaterThan(tokens.count, 0, "The check shows no subtitle")
        XCTAssertFalse(tokens.contains { $0.elementType == .button }, "A lookup could reveal the answer")
        let glossed = tokens.map(\.label).filter { $0.contains(", ") }
        XCTAssertEqual(glossed, [], "The check showed English under its words")
        let english = app.staticTexts.matching(identifier: "english-line").allElementsBoundByIndex
        XCTAssertFalse(english.contains { screen.intersects($0.frame) }, "The check showed its line in English")
    }

    /// Opening a card in Your words says it, the word in Japanese and then its meaning, the way a
    /// new-word card does.
    func testOpeningACardInYourWordsSaysIt() throws {
        let app = launch(["-seedWords", "-words"])
        let cards = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'word-'"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 6), "Your words has no cards")
        cards.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["opened-card"].firstMatch.waitForExistence(timeout: 3))
        try assertSaid(app, times: 1, "on opening the card")
    }

    /// The trace holds `times` pairs of a Japanese recording followed by an English one, and no line
    /// fell back to the system voice.
    private func assertSaid(_ app: XCUIApplication, times: Int, _ moment: String,
                            file: StaticString = #filePath, line: UInt = #line) throws {
        let said = NSPredicate { _, _ in
            self.traced(app).filter { $0.name.hasPrefix("voice-") || $0.name.hasPrefix("system-") }.count >= times * 2
        }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: said, object: nil)], timeout: 3)
        let lines = traced(app).map(\.name).filter { $0.hasPrefix("voice-") || $0.hasPrefix("system-") }
        XCTAssertEqual(lines.count, times * 2, "Said \(lines) \(moment)", file: file, line: line)
        for pair in stride(from: 0, to: lines.count - 1, by: 2) {
            XCTAssertTrue(lines[pair].hasPrefix("voice-ja-"), "\(lines) \(moment)", file: file, line: line)
            XCTAssertTrue(lines[pair + 1].hasPrefix("voice-en-"), "\(lines) \(moment)", file: file, line: line)
        }
    }

    /// After the deal the same word stays in the hand as the speakers change.
    func testPlayTheClipCountsTheWord() {
        let app = launch(["-manual"])
        let seen = app.buttons["words-seen"]
        XCTAssertTrue(card(app, "face up").waitForExistence(timeout: 6))
        let word = app.staticTexts["card-word"].label
        let before = count(seen)
        app.buttons["play-clip"].tap()
        let counted = NSPredicate { _, _ in self.count(seen) == before + 1 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: counted, object: nil)], timeout: 3),
                       .completed, "The counter read \(count(seen)), not \(before + 1)")
        let hand = app.buttons["hand-card"]
        XCTAssertTrue(hand.waitForExistence(timeout: 4))
        XCTAssertTrue(hand.label.hasPrefix(word))
        let frame = hand.frame
        let front = app.descendants(matching: .any)["active-clip"].firstMatch
        let first = front.label
        front.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'active-clip' AND label != %@", first)
        ).firstMatch.waitForExistence(timeout: 4))
        XCTAssertEqual(hand.frame, frame)
        XCTAssertTrue(hand.label.hasPrefix(word))
    }

    /// A check plays its clip first with no question on screen; when the clip ends the four answers
    /// come up. A right answer then pops the word's card with its status pill, buzzes yes, and
    /// "+20 EXP" shows as the card returns to the deck. The answer earns no new word.
    func testACheckPlaysItsClipThenAsks() {
        let app = launch(["-jump", "tests", "-markRight"])
        XCTAssertTrue(app.descendants(matching: .any)["test-page"].firstMatch.waitForExistence(timeout: 5))
        let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-'"))
        // A two-second clip can finish before XCTest gets its first snapshot. Compare the real
        // player-end notification to the appearance of the sheet containing replay and answers.
        // The longest clip runs 5.2 seconds.
        let right = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-right' AND enabled == true")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10), "No answers after the clip")
        let order = traced(app).map(\.name).filter { $0 == "recallBack" || $0.hasPrefix("check") }
        XCTAssertEqual(order, ["recallBack", "checkClipEnded", "checkShown"])
        XCTAssertFalse(app.staticTexts["recall-back"].exists)
        XCTAssertTrue(app.staticTexts["test-question"].exists)
        let question = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        question.name = "Open recall card"
        question.lifetime = .keepAlways
        add(question)
        XCTAssertEqual(answers.count, 4)
        let replay = app.buttons["test-replay"]
        XCTAssertTrue(replay.isHittable)
        XCTAssertGreaterThanOrEqual(replay.frame.height, 44)
        XCTAssertFalse(app.buttons["tab-watch"].exists)
        replay.tap()
        XCTAssertEqual(answers.count, 4)
        let seen = app.buttons["words-seen"].label
        right.tap()
        let pill = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'status-pill' AND label CONTAINS ' is '")).firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 3), "No word status after a correct answer")
        // A snapshot taken after the card can miss the shorter EXP notice. Its own view records
        // the amount on the first visible frame. Check the real level total as well.
        let marks = traced(app).map(\.name)
        XCTAssertTrue(marks.contains("expShown-20"), "\(marks)")
        XCTAssertTrue(app.buttons["level-pill"].label.contains("130 EXP"))
        XCTAssertEqual(app.buttons["words-seen"].label, seen)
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
        let keepGoing = app.buttons.matching(NSPredicate(format: "identifier == 'keep-going' AND enabled == true")).firstMatch
        XCTAssertTrue(keepGoing.waitForExistence(timeout: 12), "No Legendary showcase")
        let gold = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'stage-card'")).firstMatch
        XCTAssertTrue(gold.descendants(matching: .any).matching(NSPredicate(format: "value == 'Legendary'")).firstMatch.exists,
                      "The showcase card never came round gold")
        XCTAssertTrue(app.staticTexts["haptic-trace"].label.contains("rise"), "No climbing buzz before the turn")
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
