// Speaks each sentence with Apple's Japanese voice and records where every word starts.
// Runs on a Mac: swift scripts/content/tts.swift <sentences.json> <out-dir>
// sentences.json is [{"id": "...", "text": "..."}]. Writes <id>.caf and <id>.marks.json per sentence,
// where marks are the synthesizer's own word markers (UTF-16 range in the text, sample offset in the audio).
import AVFoundation
import Foundation

struct Sentence: Decodable { let id: String; let text: String }
struct Mark: Encodable { let location: Int; let length: Int; let sample: Int }
struct Marks: Encodable { let sampleRate: Double; let samples: Int; let voice: String; let marks: [Mark] }

let args = CommandLine.arguments
let sentences = try JSONDecoder().decode([Sentence].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let outDir = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ja-JP" }
let voice = voices.filter { $0.name.hasPrefix("Kyoko") }.max { $0.quality.rawValue < $1.quality.rawValue }
    ?? AVSpeechSynthesisVoice(language: "ja-JP")!
print("voice: \(voice.name) \(voice.identifier) quality \(voice.quality.rawValue)")

let synth = AVSpeechSynthesizer()
for sentence in sentences {
    let utterance = AVSpeechUtterance(string: sentence.text)
    utterance.voice = voice
    utterance.rate = 0.46
    var file: AVAudioFile?
    var samples = 0
    var marks: [Mark] = []
    var sampleRate = 0.0
    let done = DispatchSemaphore(value: 0)
    synth.write(utterance, toBufferCallback: { buffer in
        guard let pcm = buffer as? AVAudioPCMBuffer else { return }
        if pcm.frameLength == 0 { done.signal(); return }
        if file == nil {
            sampleRate = pcm.format.sampleRate
            file = try? AVAudioFile(forWriting: outDir.appendingPathComponent("\(sentence.id).caf"),
                                    settings: pcm.format.settings, commonFormat: pcm.format.commonFormat,
                                    interleaved: pcm.format.isInterleaved)
        }
        try? file?.write(from: pcm)
        samples += Int(pcm.frameLength)
    }, toMarkerCallback: { markers in
        for m in markers where m.mark == .word {
            marks.append(Mark(location: m.textRange.location, length: m.textRange.length, sample: Int(m.byteSampleOffset)))
        }
    })
    while done.wait(timeout: .now() + 0.01) == .timedOut {
        RunLoop.current.run(until: Date().addingTimeInterval(0.01))
    }
    file = nil
    let out = Marks(sampleRate: sampleRate, samples: samples, voice: voice.name, marks: marks)
    try JSONEncoder().encode(out).write(to: outDir.appendingPathComponent("\(sentence.id).marks.json"))
    print("\(sentence.id): \(samples) samples, \(marks.count) marks")
}
