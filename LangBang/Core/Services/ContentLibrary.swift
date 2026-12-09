import Foundation

/// The bundled sample catalogue: topics, clips, the hand-written dictionary and the placement test.
/// Built by `scripts/content/build_clips.py`; a real catalogue replaces this behind the same shape.
struct ContentLibrary {
    /// The language these clips are in. One bundle per language.
    var language = "ja"
    let topics: [Topic]
    let clips: [Clip]
    let words: [String: Word]
    var study: StudyConfig = .fallback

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
        // study.json arrives with the content work; until then the placement test uses the fallback.
        let study = bundle.url(forResource: "study", withExtension: "json")
            .flatMap { try? decoder.decode(StudyConfig.self, from: Data(contentsOf: $0)) } ?? .fallback
        // A topic shows only once it has clips, so a topic waiting on real footage stays hidden.
        let topics = clipFile.topics.filter { topic in clipFile.clips.contains { $0.topic == topic.id } }
        return ContentLibrary(topics: topics, clips: clipFile.clips,
                              words: Dictionary(uniqueKeysWithValues: words.map { ($0.id, $0) }), study: study)
    }

    /// Clips in clip order: the picked topics alternate so one never runs dry first, then the other
    /// topics follow, so a topic with only a few clips still has a feed behind it.
    func clipOrder(for topics: [String]) -> [Clip] {
        let lanes = topics.map { topic in clips.filter { $0.topic == topic } }
        let longest = lanes.map(\.count).max() ?? 0
        let picked = (0..<longest).flatMap { row in lanes.compactMap { row < $0.count ? $0[row] : nil } }
        return picked + clips.filter { !topics.contains($0.topic) }
    }

    func clip(_ id: String) -> Clip? { clips.first { $0.id == id } }
    func topic(_ id: String) -> Topic? { topics.first { $0.id == id } }

    func videoURL(for clip: Clip) -> URL? {
        let name = (clip.video as NSString).deletingPathExtension
        return Bundle.main.url(forResource: name, withExtension: "mp4")
    }
}
