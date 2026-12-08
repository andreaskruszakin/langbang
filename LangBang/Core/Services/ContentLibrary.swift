import Foundation

/// The bundled sample catalogue: topics, clips and the hand-written dictionary.
/// Built by `scripts/content/build_clips.py`; a real catalogue replaces this behind the same shape.
struct ContentLibrary {
    /// The language these clips are in. One bundle per language.
    var language = "ja"
    let topics: [Topic]
    let clips: [Clip]
    let words: [String: Word]

    private struct ClipFile: Decodable {
        let topics: [Topic]
        let clips: [Clip]
    }

    static func bundled(_ bundle: Bundle = .main) -> ContentLibrary {
        let decoder = JSONDecoder()
        guard let clipsURL = bundle.url(forResource: "clips", withExtension: "json"),
              let wordsURL = bundle.url(forResource: "words", withExtension: "json"),
              let clipFile = try? decoder.decode(ClipFile.self, from: Data(contentsOf: clipsURL)),
              let words = try? decoder.decode([Word].self, from: Data(contentsOf: wordsURL))
        else {
            assertionFailure("Bundled content is missing or malformed")
            return ContentLibrary(topics: [], clips: [], words: [:])
        }
        // A topic shows only once it has clips, so a topic waiting on real footage stays hidden.
        let topics = clipFile.topics.filter { topic in clipFile.clips.contains { $0.topic == topic.id } }
        return ContentLibrary(topics: topics, clips: clipFile.clips,
                              words: Dictionary(uniqueKeysWithValues: words.map { ($0.id, $0) }))
    }

    func clip(_ id: String) -> Clip? { clips.first { $0.id == id } }
    func topic(_ id: String) -> Topic? { topics.first { $0.id == id } }

    func videoURL(for clip: Clip) -> URL? {
        let name = (clip.video as NSString).deletingPathExtension
        return Bundle.main.url(forResource: name, withExtension: "mp4")
    }
}
