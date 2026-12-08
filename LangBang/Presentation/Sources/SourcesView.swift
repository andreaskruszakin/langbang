import SwiftUI

/// Where the sample content comes from, the placeholder rule, and the local event log.
struct SourcesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            Section("Clips") {
                Credit(title: "Voices", detail: "ElevenLabs voices Fumi (food), Ishibashi (Tokyo life) and Kano (anime and games), from ElevenLabs' shared library, generated for this demo.")
                Credit(title: "Video", detail: "Backgrounds generated with FFmpeg: gradients, grain and one kanji per clip.")
                Credit(title: "Talk", detail: "Bang is an ElevenLabs conversational agent speaking with Fumi's voice. What you say goes to ElevenLabs to be heard and answered, and nothing is kept in the app.")
                Credit(title: "Sentences and timings", detail: "Written by hand. Word timings come from ElevenLabs' character timestamps.")
            }
            Section("Real people in the feed") {
                ForEach(app.library.clips.filter { $0.id.hasPrefix("real-") }) { clip in
                    Credit(title: clip.plainSentence, detail: clip.voice)
                }
            }
            if !TalkClip.bundled.isEmpty {
                Section("People on the welcome screen") {
                    ForEach(TalkClip.bundled) { clip in
                        Credit(title: "\(Language.named(clip.language)?.name ?? clip.language): \(clip.author)",
                               detail: "\(clip.title). \(clip.licence), from Wikimedia Commons, cut to six seconds.")
                    }
                }
            }
            Section("Dictionary") {
                Credit(title: "Meanings", detail: "Written by hand for the 59 sample words. The real app would use JMdict (EDRDG, CC BY-SA 4.0), credited here.")
                Credit(title: "Examples", detail: "Written by hand. Tatoeba sentences (CC BY 2.0 FR) would replace them, credited per sentence.")
                Credit(title: "Frequency bands", detail: "Estimated by hand. Not from a corpus yet.")
            }
            Section("Learning rules") {
                Credit(title: "When a word comes back", detail: ReturnRule.label)
            }
            Section("Logged on this phone (\(app.events.recent.count))") {
                if app.events.recent.isEmpty {
                    Text("Nothing yet. Every view, tap, save and mode change writes one line here.")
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
