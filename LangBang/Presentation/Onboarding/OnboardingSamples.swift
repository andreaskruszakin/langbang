import Foundation

/// Made up for the demo. LangBang has no users yet, so these four reviews, the rating and the
/// learner count are written for the exercise, and Sources says so. They all live here so they can
/// go in one edit before anything public (ONBOARDING.md, "Sample content, said plainly").
enum OnboardingSamples {
    struct Review: Identifiable {
        let title: String
        /// "Nov 3, mika_learns", or a name alone.
        let byline: String
        let text: String
        var id: String { title }
    }

    /// The two that slide in on Good news.
    static let goodNews = [
        Review(title: "Finally stuck", byline: "Nov 3, mika_learns",
               text: "Three apps and two textbooks before this. Turns out I just needed to watch people talk about food."),
        Review(title: "Dangerously watchable", byline: "Oct 21, tomdoesjapan",
               text: "Opened it for five minutes on the train. Missed my stop. Learned 塩むすび."),
    ]

    /// The two under the rating on Reviews.
    static let reviews = [
        Review(title: "The only app I open on purpose", byline: "Hana K.",
               text: "I have quit every language app I ever paid for. This one I just kept scrolling, and one day I understood a whole ramen review without looking anything up."),
        Review(title: "My commute is in Japanese now", byline: "Sep 12, devon.w",
               text: "Ten clips, one new word, a little test. It never feels like studying."),
    ]

    static let rating = "4.9"
    static let ratingLine = "out of 5 on the App Store"
    static let learners = "12,000"
    static let learnersLine = "people learning this week"

    /// Topics drawn as "soon" on Topics. The bundle has no clips or topic entries for them yet.
    static let soonTopics: [(glyph: String, name: String)] = [("音", "Music"), ("旅", "Travel"), ("笑", "Comedy")]
}
