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
        // Tap both ends without letting XCTest scroll a covered word into view.
        let app = open(at: "real-40:11", tab: "grammar")
        let first = app.buttons["ぞ"]
        let last = app.buttons["食べちゃった"]
        let top = app.buttons["Back to word"].frame.maxY
        let bottom = app.buttons["Grammar"].frame.minY
        let origin = app.coordinate(withNormalizedOffset: .zero)
        func tapVisibleWord(_ word: XCUIElement) {
            let frame = word.frame
            XCTAssertGreaterThanOrEqual(frame.minY, top)
            XCTAssertLessThanOrEqual(frame.maxY, bottom)
            origin.withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            XCTAssertTrue(word.isSelected)
        }
        let note = any(app, "grammar-note")
        let before = note.label
        tapVisibleWord(first)
        XCTAssertNotEqual(note.label, before, "Picking a word in the first line didn't move Grammar to that line")
        tapVisibleWord(last)
        XCTAssertEqual(note.label, before)
    }
}
