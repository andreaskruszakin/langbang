import XCTest

/// The dictionary against the Study Flow Narrative: pitch on Meaning and 日本語, stroke order,
/// radical, frequency, parts and example words on Kanji, tappable parts with a summary on Grammar,
/// and a line strip that holds every line of the clip.
final class DictionaryUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func open(at: String, tab: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "2.05", "-dictionaryAt", at]
            + (tab.map { ["-dictionaryTab", $0] } ?? [])
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["dictionary"].firstMatch.waitForExistence(timeout: 6))
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testEveryTabCarriesWhatTheBriefLists() {
        // 至高 in real-13: two kanji, both parts of other kanji, and a pitch that never falls.
        let app = open(at: "real-13:8")
        XCTAssertTrue(any(app, "pitch").waitForExistence(timeout: 3))
        XCTAssertEqual(any(app, "pitch").label, "Pitch: Rises, then stays up")

        app.buttons["日本語"].tap()
        XCTAssertTrue(any(app, "definition-ja").waitForExistence(timeout: 2))
        XCTAssertTrue(any(app, "pitch").exists, "日本語 lacks the pitch row Meaning has")

        app.buttons["Kanji"].tap()
        XCTAssertTrue(any(app, "stroke-order").waitForExistence(timeout: 2))
        XCTAssertEqual(any(app, "stroke-order").label, "Stroke order, 6 strokes")
        XCTAssertTrue(any(app, "kanji-frequency").label.hasPrefix("No. "))
        XCTAssertTrue(any(app, "kanji-part-of").exists)
        XCTAssertTrue(any(app, "kanji-examples").exists)

        app.buttons["Grammar"].tap()
        XCTAssertTrue(any(app, "grammar-summary").waitForExistence(timeout: 2))
        let note = any(app, "grammar-note")
        let before = note.label
        let first = any(app, "grammar-part-0")
        XCTAssertFalse(first.isSelected, "至高 is not in the line's first part")
        first.tap()
        XCTAssertTrue(first.isSelected)
        XCTAssertNotEqual(note.label, before, "Tapping a part didn't change the note")
    }

    func testLineStripHoldsEveryLineOfTheClip() {
        // あー 食べちゃった, the last of real-40's three lines: all three are in the strip, and ぞ,
        // said only in the first, moves Grammar to that line when tapped. The strip's words go by
        // their text, since the sheet's identifier covers theirs.
        let app = open(at: "real-40:11", tab: "grammar")
        XCTAssertNotNil(onScreen(app.buttons["食べちゃった"]), "The current line isn't in view")
        let first = onScreen(app.buttons["ぞ"])
        XCTAssertNotNil(first, "The first line isn't in view")
        let note = any(app, "grammar-note")
        let before = note.label
        first?.tap()
        XCTAssertNotEqual(note.label, before, "Picking a word in the first line didn't move Grammar to that line")
    }

    /// The element once it is on screen, within three seconds.
    private func onScreen(_ element: XCUIElement) -> XCUIElement? {
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isHittable == true"), object: element)
        return XCTWaiter().wait(for: [hittable], timeout: 3) == .completed ? element : nil
    }
}
