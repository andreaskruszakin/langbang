import SwiftUI

/// Where the sample content comes from, the learning rules, and the local event log.
struct SourcesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            Section("Bangs") {
                Credit(title: "Bangs", detail: "Every bang is a real person, cut from a freely licensed video on Wikimedia Commons. Each one is credited below.")
                Credit(title: "Sentences and timings", detail: "Transcribed and timed by hand, then checked against a speech-to-text pass.")
                Credit(title: "Talk", detail: "Bang is an ElevenLabs conversational agent speaking with Fumi's voice. What you say goes to ElevenLabs to be heard and answered, and nothing is kept in the app.")
                Credit(title: "Word voice", detail: "The new-word card and the dictionary say each word, then what it means, in Fumi's voice from ElevenLabs. Every line was recorded once and ships inside the app, so hearing a word sends nothing anywhere.")
            }
            Section("Real people in the feed") {
                ForEach(app.library.clips.filter { $0.id.hasPrefix("real-") }) { clip in
                    Credit(title: clip.plainSentence, detail: clip.voice)
                }
            }
            if !TalkClip.bundled.isEmpty {
                Section("Talking clips in the app") {
                    ForEach(TalkClip.bundled) { clip in
                        Credit(title: "\(Language.named(clip.language)?.name ?? clip.language): \(clip.author)",
                               detail: "\(clip.title). \(clip.licence), from Wikimedia Commons, cut to six seconds.")
                    }
                }
            }
            Section("Dictionary") {
                Credit(title: "Meanings", detail: "Written by hand for the sample words.")
                Credit(title: "Examples", detail: "Written by hand. Tatoeba sentences (CC BY 2.0 FR) would replace them, credited per sentence.")
                Credit(title: "Frequency bands", detail: "Estimated by hand. Not from a corpus yet.")
                Credit(title: "Japanese definitions, kanji and grammar notes", detail: "Written by an AI model for these sample words, not taken from a licensed dictionary. The 日本語, Kanji and Grammar tabs show them. A real dictionary would replace them, credited here.")
            }
            Section("Dictionary data") {
                ForEach(Self.datasets, id: \.title) { Credit(title: $0.title, detail: $0.detail) }
            }
            Section("Learning rules") {
                Credit(title: "Rounds", detail: "Each round opens on a bang with the new word the most later bangs say, plays ten bangs with words you are learning, then checks five of them. A right answer moves a word up a level, four levels in all. These are the planner's placeholder numbers, not a tested scheduler.")
                Credit(title: "Placement", detail: "Six words, commonest first, stopping at the first miss. Every word as common as the last one you got right starts at the top level, and so do particles. \(skipLine)")
                Credit(title: "EXP", detail: "10 for a bang you watch most of, 20 for a right answer, 50 for a finished round. Placeholder numbers too.")
                Credit(title: "Reviews", detail: "The reviews, the rating and the learner count in onboarding are made up for this demo.")
            }
            Section("Logged on this phone (\(app.events.recent.count))") {
                if app.events.recent.isEmpty {
                    Text("Nothing yet. Every bang, card, answer and setting change writes one line here.")
                        .foregroundStyle(.secondary)
                }
                ForEach(app.events.recent.prefix(30)) { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.name).font(.system(size: 14, weight: .medium))
                        Text(line.fields.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", "))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(LBColor.ink)
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The bundled dictionary datasets, each with the attribution line its licence asks for, as
    /// listed in `Docs/langbang/exercise-v1/content.md`, "Sources and licences".
    private static let datasets: [(title: String, detail: String)] = [
        ("Pitch accent: Kanjium, CC BY-SA 4.0",
         "The pitch accent notation was provided by Uros O. through his free database, Kanjium."),
        ("Kanji strokes, radicals and frequency: KANJIDIC2, CC BY-SA 4.0",
         "This app uses the KANJIDIC2 file, the property of the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence (https://www.edrdg.org/edrdg/licence.html)."),
        ("Example words: JMdict, CC BY-SA 4.0",
         "This app uses the JMdict dictionary file, the property of the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence (https://www.edrdg.org/edrdg/licence.html)."),
        ("Kanji parts: KRADFILE, CC BY-SA 4.0",
         "This app uses the KRADFILE files, copyright Michael Raine, James Breen and the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence."),
        ("Stroke order: KanjiVG, CC BY-SA 3.0",
         "Stroke order data from KanjiVG (https://kanjivg.tagaini.net), copyright Ulrich Apel, CC BY-SA 3.0."),
    ]

    /// What skipping the placement test assumes, read from `study.json`.
    private var skipLine: String {
        let band = app.library.study.placement.defaultResult
        guard let named = FrequencyBand(rawValue: band) else { return "Skipping starts every word as new." }
        return "Skipping counts every word up to \(named.short.lowercased()) as known."
    }
}

private struct Credit: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 15, weight: .medium))
            Text(detail).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
