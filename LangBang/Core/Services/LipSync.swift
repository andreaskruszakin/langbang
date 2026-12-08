import Foundation

/// Bang's speech as it will be heard: mouth shapes timed from the character alignment ElevenLabs
/// sends with each audio chunk, and the loudness of the audio itself.
///
/// Times are seconds on the voice's own timeline (for a call, the audio player's clock), never the
/// moment a chunk arrived. The agent sends a reply faster than it plays, so arrival time says
/// nothing about when a syllable is heard.
///
/// Every Japanese syllable ends on one of five vowels, so five shapes plus closed lips cover it.
/// Kanji arrive as single characters with no reading, so each chunk's text goes through
/// `CFStringTokenizer`, whose Latin transcription reads it on device (今日 → kyou). Each word's
/// vowels are then spread across the time its characters take. English glosses go through the
/// same path and come out rougher, which is fine for a dot.
nonisolated struct LipSync: Equatable {
    enum Mouth: Equatable { case rest, closed, a, i, u, e, o }

    /// Where the mouth is at one moment: easing `from` into `to`, `progress` 0...1.
    struct Frame: Equatable {
        let from: Mouth
        let to: Mouth
        let progress: Double
    }

    /// The voice at one moment. `frame` is nil when no alignment came, so only loudness drives it.
    struct Sample: Equatable {
        let frame: Frame?
        let level: Double
    }

    private struct Key: Equatable {
        let at: TimeInterval
        let mouth: Mouth
    }

    private var keys: [Key] = []
    private var end: TimeInterval = 0
    /// Loudness in `window`-long steps from the timeline's start, 0...1.
    private var levels: [Double] = []

    /// How long a change of shape takes. Short, so the mouth keeps up with fast speech.
    static let blend: TimeInterval = 0.05
    /// The loudness step: about one syllable's attack.
    static let window: TimeInterval = 0.04

    /// Adds one chunk's alignment. `base` is when its first sample plays on the timeline.
    mutating func add(chars: [String], startsMs: [Double], durationsMs: [Double], at base: TimeInterval) {
        let count = min(chars.count, startsMs.count, durationsMs.count)
        guard count > 0 else { return }
        keys.removeAll { $0.at < base - 2 }

        for word in Self.words(Array(chars.prefix(count))) {
            let from = base + startsMs[word.chars.lowerBound] / 1000
            let last = word.chars.upperBound - 1
            let to = base + (startsMs[last] + durationsMs[last]) / 1000
            let parts = Self.mouths(word.reading)
            guard !parts.isEmpty else {
                keys.append(Key(at: from, mouth: .rest))
                continue
            }
            let total = parts.reduce(0) { $0 + $1.weight }
            var at = from
            for part in parts {
                keys.append(Key(at: at, mouth: part.mouth))
                at += (to - from) * part.weight / total
            }
        }
        let lastChar = count - 1
        end = max(end, base + (startsMs[lastChar] + durationsMs[lastChar]) / 1000)
        keys.sort { $0.at < $1.at }
    }

    /// Adds loudness for audio that starts at `base`, one value per `window`.
    mutating func addLevels(_ values: [Double], at base: TimeInterval) {
        let first = max(0, Int((base / Self.window).rounded()))
        if levels.count < first + values.count {
            levels.append(contentsOf: repeatElement(0, count: first + values.count - levels.count))
        }
        levels.replaceSubrange(first..<first + values.count, with: values)
    }

    mutating func clear() {
        keys = []
        end = 0
        levels = []
    }

    /// The voice at `t` on the timeline.
    func sample(at t: TimeInterval) -> Sample {
        let index = Int(t / Self.window)
        let level = index >= 0 && index < levels.count ? levels[index] : 0
        return Sample(frame: keys.isEmpty ? nil : frame(at: t), level: level)
    }

    /// The shape at `t`. Before the first key, after the last character, or with nothing queued,
    /// the mouth is at rest.
    func frame(at t: TimeInterval) -> Frame {
        guard let index = keys.lastIndex(where: { $0.at <= t }) else {
            return Frame(from: .rest, to: .rest, progress: 1)
        }
        if t >= end {
            let last = keys[index].mouth
            return Frame(from: last, to: .rest, progress: min(1, (t - end) / Self.blend))
        }
        let previous = index > 0 ? keys[index - 1].mouth : .rest
        return Frame(from: previous, to: keys[index].mouth, progress: min(1, (t - keys[index].at) / Self.blend))
    }

    // MARK: Reading

    private struct Word {
        let chars: Range<Int>
        let reading: String
    }

    /// Splits the chunk's characters into words and reads each one in Latin letters.
    private static func words(_ chars: [String]) -> [Word] {
        let text = chars.joined()
        // Where each character starts in UTF-16, which is how the tokenizer counts.
        var offsets: [Int] = []
        var offset = 0
        for char in chars {
            offsets.append(offset)
            offset += char.utf16.count
        }
        let cf = text as CFString
        let tokenizer = CFStringTokenizerCreate(
            nil, cf, CFRange(location: 0, length: CFStringGetLength(cf)),
            kCFStringTokenizerUnitWordBoundary, Locale(identifier: "ja") as CFLocale)

        var words: [Word] = []
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let first = offsets.firstIndex { $0 >= range.location } ?? chars.count
            let after = offsets.firstIndex { $0 >= range.location + range.length } ?? chars.count
            guard first < after else { continue }
            let latin = CFStringTokenizerCopyCurrentTokenAttribute(tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String
            words.append(Word(chars: first..<after, reading: latin ?? chars[first..<after].joined()))
        }
        return words
    }

    /// The shapes in one word's reading, each with a share of the word's time. Vowels get a full
    /// share; lips closing (m, b, p, a final n, a doubled consonant) get a short one.
    private static func mouths(_ reading: String) -> [(mouth: Mouth, weight: Double)] {
        let letters = Array(reading.folding(options: .diacriticInsensitive, locale: nil).lowercased())
        let vowels: [Character: Mouth] = ["a": .a, "i": .i, "u": .u, "e": .e, "o": .o]
        var parts: [(mouth: Mouth, weight: Double)] = []
        for (index, letter) in letters.enumerated() {
            let next = index + 1 < letters.count ? letters[index + 1] : nil
            if let vowel = vowels[letter] {
                parts.append((vowel, 1))
            } else if "mbp".contains(letter), let next, vowels[next] != nil {
                parts.append((.closed, 0.4))
            } else if letter == "n", next.map({ vowels[$0] == nil && $0 != "y" }) ?? true {
                parts.append((.closed, 0.6))
            } else if letter.isLetter, letter == next, vowels[letter] == nil {
                parts.append((.closed, 0.6))
            }
        }
        return parts
    }
}
