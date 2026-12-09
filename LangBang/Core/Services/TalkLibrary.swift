import Foundation

/// Real people talking, one short clip per language. Onboarding v1 played them on its welcome
/// screen; since v2 no screen shows them, and they stay credited while the bundle carries them.
/// Freely licensed footage from Wikimedia Commons, listed with its author and licence in `talk.json`
/// and credited on the Sources screen.
struct TalkClip: Decodable, Identifiable, Hashable {
    let file: String
    let language: String
    let title: String
    let author: String
    let licence: String
    let sourceURL: String

    var id: String { file }

    var url: URL? {
        Bundle.main.url(forResource: (file as NSString).deletingPathExtension, withExtension: "mp4")
    }

    /// Bundled clips in catalogue order, skipping any whose file is missing.
    static let bundled: [TalkClip] = {
        guard let url = Bundle.main.url(forResource: "talk", withExtension: "json"),
              let clips = try? JSONDecoder().decode([TalkClip].self, from: Data(contentsOf: url))
        else { return [] }
        let order = Language.catalogue.map(\.id)
        return clips
            .filter { $0.url != nil }
            .sorted { (order.firstIndex(of: $0.language) ?? .max) < (order.firstIndex(of: $1.language) ?? .max) }
    }()
}
