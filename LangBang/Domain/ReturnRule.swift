import Foundation

/// PLACEHOLDER for Lucas's learning mechanics. Nothing here is a real scheduler.
///
/// The stand-in rule: a saved word comes back in the next clip that contains it, pulled forward
/// so that exactly two other clips sit in between. When it comes back, a tap on it means
/// "still learning" and letting it pass means "caught". LangBang's own engine replaces this file.
enum ReturnRule {
    static let label = "Placeholder rule: a saved word returns two clips later. Lucas's scheduler replaces it."
    static let gap = 2

    /// Moves the next clip that contains `wordID` up to `currentIndex + gap + 1`, if it sits further away.
    static func pullForward<Item>(_ items: inout [Item], wordID: String, after currentIndex: Int,
                                  clip: (Item) -> Clip) {
        let target = currentIndex + gap + 1
        guard let found = items.indices.first(where: { $0 > currentIndex && clip(items[$0]).contains(wordID) }),
              found > target, target < items.count else { return }
        let item = items.remove(at: found)
        items.insert(item, at: target)
    }

    /// Saved words that come back in `clip`: still being learned and first saved somewhere else.
    static func returning(in clip: Clip, saved: [SavedWord]) -> [SavedWord] {
        saved.filter { $0.status != .caught && $0.clipID != clip.id && clip.contains($0.wordID) }
    }
}

/// The order clips play in. Topics alternate so a two-topic feed doesn't run one topic dry first,
/// and every other clip is a real person talking, so they show up from the second swipe. A topic
/// with no real clips of its own borrows them from the other topics rather than going without.
enum FeedOrder {
    static func clips(for topics: [String], in library: ContentLibrary) -> [Clip] {
        let voiced = alternate(topics.map { topic in library.clips.filter { $0.topic == topic && !$0.isRealPerson } })
        let picked = alternate(topics.map { topic in library.clips.filter { $0.topic == topic && $0.isRealPerson } })
        let borrowed = library.clips.filter { $0.isRealPerson && !topics.contains($0.topic) }
        return alternate([voiced, picked + borrowed])
    }

    /// Round-robin through the lanes until every one runs out.
    private static func alternate(_ lanes: [[Clip]]) -> [Clip] {
        let longest = lanes.map(\.count).max() ?? 0
        return (0..<longest).flatMap { row in lanes.compactMap { row < $0.count ? $0[row] : nil } }
    }
}
