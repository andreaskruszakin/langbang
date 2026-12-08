import Foundation

/// A language LangBang can teach. The catalogue lists the ones planned; a language is live when
/// the bundle has clips for it. v0 ships Japanese only.
struct Language: Identifiable, Hashable {
    let id: String
    let name: String
    /// The language's name in its own script, the way a speaker would write it.
    let native: String
    /// "Delicious" in this language, for the welcome screen's word cloud.
    let sample: String

    static let catalogue: [Language] = [
        Language(id: "ja", name: "Japanese", native: "日本語", sample: "美味しい"),
        Language(id: "ko", name: "Korean", native: "한국어", sample: "맛있어"),
        Language(id: "es", name: "Spanish", native: "Español", sample: "delicioso"),
        Language(id: "fr", name: "French", native: "Français", sample: "délicieux"),
        Language(id: "de", name: "German", native: "Deutsch", sample: "lecker"),
        Language(id: "zh", name: "Chinese", native: "中文", sample: "好吃"),
        Language(id: "it", name: "Italian", native: "Italiano", sample: "buonissimo"),
        Language(id: "pt", name: "Portuguese", native: "Português", sample: "gostoso"),
        Language(id: "nl", name: "Dutch", native: "Nederlands", sample: "heerlijk"),
        Language(id: "tr", name: "Turkish", native: "Türkçe", sample: "lezzetli"),
    ]

    static func named(_ id: String) -> Language? { catalogue.first { $0.id == id } }
}

/// How much the learner already knows. Sets the subtitle defaults; the feed's mechanics stay Lucas's.
enum Level: String, Codable, CaseIterable, Identifiable {
    case new, some, getBy
    var id: String { rawValue }

    var title: String {
        switch self {
        case .new: "Brand new"
        case .some: "I know a few words"
        case .getBy: "I can follow along"
        }
    }

    var detail: String {
        switch self {
        case .new: "English under every line, readings over every word"
        case .some: "Readings over every word, English when you hold the line"
        case .getBy: "Just the sentence. Readings stay for the hard words"
        }
    }

    var icon: String {
        switch self {
        case .new: "leaf.fill"
        case .some: "flame.fill"
        case .getBy: "bolt.fill"
        }
    }
}
