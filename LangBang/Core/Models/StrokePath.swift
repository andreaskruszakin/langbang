import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// One step of a kanji stroke, in the 109 by 109 box KanjiVG draws on.
enum StrokeSegment: Equatable {
    case move(CGPoint)
    case line(CGPoint)
    /// A cubic curve to the first point, pulled by the two controls.
    case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)
    case close
}

/// Reads the SVG path data KanjiVG gives each stroke (`M20.5,33.5c1.93,0.62,…`) into segments the
/// Kanji tab draws. It knows the commands KanjiVG uses, M, L, C, S and Z in both cases, and stops at
/// anything else, keeping what it read so far.
enum StrokePath {
    static func parse(_ data: String) -> [StrokeSegment] {
        let tokens = tokenize(data)
        var index = 0
        var segments: [StrokeSegment] = []
        var current = CGPoint.zero, start = CGPoint.zero
        /// The previous curve's second control, which an S reflects for its first.
        var lastControl: CGPoint?
        var command: Character?

        func take(_ count: Int) -> [CGFloat]? {
            guard index + count <= tokens.count else { return nil }
            var values: [CGFloat] = []
            for token in tokens[index..<index + count] {
                guard case .number(let value) = token else { return nil }
                values.append(CGFloat(value))
            }
            index += count
            return values
        }

        while index < tokens.count {
            if case .command(let letter) = tokens[index] {
                command = letter
                index += 1
            }
            guard let letter = command else { return segments }
            let origin = letter.isLowercase ? current : .zero
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }

            switch letter.uppercased() {
            case "M":
                guard let n = take(2) else { return segments }
                current = point(n[0], n[1])
                start = current
                lastControl = nil
                segments.append(.move(current))
                // Pairs after a move are lines.
                command = letter.isLowercase ? "l" : "L"
            case "L":
                guard let n = take(2) else { return segments }
                current = point(n[0], n[1])
                lastControl = nil
                segments.append(.line(current))
            case "C":
                guard let n = take(6) else { return segments }
                let control1 = point(n[0], n[1]), control2 = point(n[2], n[3]), end = point(n[4], n[5])
                segments.append(.curve(to: end, control1: control1, control2: control2))
                lastControl = control2
                current = end
            case "S":
                guard let n = take(4) else { return segments }
                let control1 = lastControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let control2 = point(n[0], n[1]), end = point(n[2], n[3])
                segments.append(.curve(to: end, control1: control1, control2: control2))
                lastControl = control2
                current = end
            case "Z":
                segments.append(.close)
                current = start
                lastControl = nil
                // A number straight after a close has no command to belong to.
                guard index >= tokens.count || isCommand(tokens[index]) else { return segments }
            default:
                return segments
            }
        }
        return segments
    }

    private enum Token: Equatable {
        case command(Character)
        case number(Double)
    }

    private static func isCommand(_ token: Token) -> Bool {
        if case .command = token { return true }
        return false
    }

    /// Splits path data into commands and numbers. A number ends at a comma, a space, a letter, a
    /// minus sign that is not an exponent's, or a second decimal point: `3.2-0.18` and `.5.5` are two.
    private static func tokenize(_ data: String) -> [Token] {
        var tokens: [Token] = []
        var number = ""
        func flush() {
            if let value = Double(number) { tokens.append(.number(value)) }
            number = ""
        }
        for character in data {
            switch character {
            case "0"..."9":
                number.append(character)
            case ".":
                if number.contains(".") && !number.contains("e") { flush() }
                number.append(character)
            case "-", "+":
                if number.last == "e" || number.last == "E" {
                    number.append(character)
                } else {
                    flush()
                    number.append(character)
                }
            case "e" where !number.isEmpty, "E" where !number.isEmpty:
                number.append(character)
            default:
                flush()
                if character.isLetter { tokens.append(.command(character)) }
            }
        }
        flush()
        return tokens
    }
}
