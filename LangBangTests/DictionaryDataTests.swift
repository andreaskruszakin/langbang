import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest
@testable import StudyEngine

/// The data behind the dictionary's tabs: pitch accent, kanji strokes and the grammar of each line,
/// read from the content the app ships, so a content build that breaks them fails here.
final class DictionaryDataTests: XCTestCase {
    private static let content = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("LangBang/Resources/Content")
    private struct ClipFile: Decodable { let clips: [Clip] }

    func testPitchHighsForEachKindOfFall() {
        // 美味しい never falls; ラーメン falls after its first mora; 高い after its second;
        // 本当に after its last, so only the particle after it is low.
        XCTAssertEqual(PitchAccent(morae: ["お", "い", "し", "い"], drop: 0).highs, [false, true, true, true, true])
        XCTAssertEqual(PitchAccent(morae: ["ラ", "ー", "メ", "ン"], drop: 1).highs, [true, false, false, false, false])
        XCTAssertEqual(PitchAccent(morae: ["た", "か", "い"], drop: 2).highs, [false, true, false, false])
        XCTAssertEqual(PitchAccent(morae: ["ほ", "ん", "と", "う", "に"], drop: 5).highs,
                       [false, true, true, true, true, false])
        XCTAssertEqual(PitchAccent(morae: ["き"], drop: 0).highs, [false, true])
    }

    func testStrokePathReadsRelativeCurvesAndJoinedNumbers() {
        let segments = StrokePath.parse("M20.5,33.5c1.93,0.62,4.91,1.07,8.1,0.75C42.43,32.88,66,30.75,79.64,30c3.2-0.18,7.22,0.25,9.23,0.5")
        XCTAssertEqual(segments.count, 4)
        XCTAssertEqual(segments[0], .move(CGPoint(x: 20.5, y: 33.5)))
        guard case .curve(let end, let control1, _) = segments[1] else { return XCTFail("\(segments[1])") }
        XCTAssertEqual(control1.x, 22.43, accuracy: 0.001)
        XCTAssertEqual(end.x, 28.6, accuracy: 0.001)
        XCTAssertEqual(end.y, 34.25, accuracy: 0.001)
        // "3.2-0.18" is two numbers.
        guard case .curve(let last, let first, _) = segments[3] else { return XCTFail("\(segments[3])") }
        XCTAssertEqual(first.x, 82.84, accuracy: 0.001)
        XCTAssertEqual(first.y, 29.82, accuracy: 0.001)
        XCTAssertEqual(last.x, 88.87, accuracy: 0.001)
    }

    func testSmoothCurveReflectsThePreviousControl() {
        let segments = StrokePath.parse("M10,10C20,0,30,0,40,10s20,20,30,0")
        guard case .curve(let end, let control1, let control2) = segments[2] else { return XCTFail("\(segments)") }
        XCTAssertEqual(control1, CGPoint(x: 50, y: 20))
        XCTAssertEqual(control2, CGPoint(x: 60, y: 30))
        XCTAssertEqual(end, CGPoint(x: 70, y: 10))
    }

    func testEveryBundledStrokeStartsWithAMoveAndDraws() throws {
        let words = try JSONDecoder().decode([Word].self, from: Data(contentsOf: Self.content.appendingPathComponent("words.json")))
        let kanji = words.flatMap { $0.kanji ?? [] }
        XCTAssertGreaterThan(kanji.count, 100)
        for entry in kanji {
            for (number, data) in (entry.strokePaths ?? []).enumerated() {
                let segments = StrokePath.parse(data)
                XCTAssertEqual(segments.first.map { if case .move = $0 { true } else { false } }, true,
                               "\(entry.char) stroke \(number + 1)")
                XCTAssertGreaterThan(segments.count, 1, "\(entry.char) stroke \(number + 1)")
            }
        }
    }

    func testEveryBundledLineHasGrammarPartsThatCoverIt() throws {
        let clips = try JSONDecoder().decode(ClipFile.self, from: Data(contentsOf: Self.content.appendingPathComponent("clips.json"))).clips
        for clip in clips {
            for line in clip.sentenceLines {
                let grammar = try XCTUnwrap(line.grammar, "\(clip.id) line \(line.from)")
                XCTAssertFalse(grammar.summary.isEmpty, clip.id)
                for index in line.from..<line.to {
                    XCTAssertNotNil(grammar.part(holding: index), "\(clip.id): token \(index) is in no part")
                }
            }
        }
    }
}
