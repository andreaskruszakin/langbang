import Foundation
import Observation

/// The composition root and the app-wide learner state. Views read it from the environment;
/// feature view models take it through their initialisers.
@Observable
final class AppModel {
    enum Tab: Hashable { case watch, saved, talk }

    let library: ContentLibrary
    let events: EventLog
    let options: LaunchOptions
    private let store: LocalStore

    private(set) var state: LearnerState { didSet { store.save(state) } }
    var tab: Tab = .watch
    /// Set when a save should fly a word into the Saved tab. The root overlay plays it and clears it.
    var flyingWord: String?
    /// A short line shown over the feed ("Caught one."), cleared by the view after it shows.
    var toast: String?

    init(library: ContentLibrary = .bundled(), store: LocalStore = .standard, events: EventLog = EventLog(),
         options: LaunchOptions = .current) {
        self.library = library
        self.store = store
        self.events = events
        self.options = options
        if options.reset {
            store.reset()
            events.clear()
        }
        var state = store.load()
        if let topics = options.topics { state.topics = topics }
        self.state = state
        if options.startOnSaved { tab = .saved }
        if options.startOnTalk { tab = .talk }
        if options.seedSaved { seed() }
    }

    /// Onboarding ends by picking topics, so a learner with topics has finished it.
    var hasOnboarded: Bool { !state.topics.isEmpty }
    var language: Language { Language.named(state.language) ?? Language.catalogue[0] }
    var level: Level { state.level }
    var topics: [String] { state.topics }
    var saved: [SavedWord] { state.saved.sorted { $0.savedAt > $1.savedAt } }
    var savedSentences: [SavedSentence] { state.savedSentences.sorted { $0.savedAt > $1.savedAt } }
    var caught: Int { state.caught }

    /// Languages with clips in the bundle. Everything else in the catalogue shows as coming soon.
    func isLive(_ language: Language) -> Bool { language.id == library.language }

    func finishOnboarding(language: String, level: Level, topics: [String]) {
        state.language = language
        state.level = level
        setTopics(topics)
    }

    func setTopics(_ topics: [String]) {
        state.topics = topics
        events.log(.topicsChanged(topics))
    }

    func savedWord(_ wordID: String) -> SavedWord? { state.saved.first { $0.wordID == wordID } }
    func isKnown(_ wordID: String) -> Bool { state.known.contains(wordID) }
    func isSentenceSaved(_ clipID: String) -> Bool { state.savedSentences.contains { $0.clipID == clipID } }

    func save(_ wordID: String, from clipID: String) {
        guard savedWord(wordID) == nil else { return }
        state.saved.append(SavedWord(wordID: wordID, clipID: clipID, savedAt: .now, status: .new, timesSeen: 1))
        state.known.remove(wordID)
        events.log(.save(clip: clipID, word: wordID))
        flyingWord = library.words[wordID].map { RubySegment.parse($0.lemma).map(\.base).joined() }
    }

    func markKnown(_ wordID: String, in clipID: String) {
        state.known.insert(wordID)
        state.saved.removeAll { $0.wordID == wordID }
        events.log(.knowIt(clip: clipID, word: wordID))
    }

    func toggleSentence(_ clipID: String) {
        if isSentenceSaved(clipID) {
            state.savedSentences.removeAll { $0.clipID == clipID }
        } else {
            state.savedSentences.append(SavedSentence(clipID: clipID, savedAt: .now))
            events.log(.saveSentence(clip: clipID))
        }
    }

    /// A returning word was tapped again: still learning. Placeholder for Lucas's mechanics.
    func returnTapped(_ wordID: String, in clipID: String) {
        guard let index = state.saved.firstIndex(where: { $0.wordID == wordID }) else { return }
        state.saved[index].status = .comingBack
        state.saved[index].timesSeen += 1
        events.log(.returnTapped(clip: clipID, word: wordID))
    }

    /// A returning word passed without a tap: caught. Placeholder for Lucas's mechanics.
    func returnRecognised(_ wordID: String, in clipID: String) {
        guard let index = state.saved.firstIndex(where: { $0.wordID == wordID }),
              state.saved[index].status != .caught else { return }
        state.saved[index].status = .caught
        state.saved[index].timesSeen += 1
        state.caught += 1
        events.log(.returnRecognised(clip: clipID, word: wordID))
        toast = state.caught == 1 ? "Caught one. You knew it." : "Caught. That's \(state.caught)."
    }

    private func seed() {
        let picks: [(String, String, WordStatus)] = [
            ("oishii", "food-1", .caught), ("komu", "tokyo-1", .comingBack),
            ("shujinkou", "anime-2", .new), ("asagohan", "food-2", .new),
        ]
        state.saved = picks.enumerated().map { offset, pick in
            SavedWord(wordID: pick.0, clipID: pick.1, savedAt: .now.addingTimeInterval(Double(-offset) * 3600),
                      status: pick.2, timesSeen: pick.2 == .new ? 1 : 2)
        }
        state.savedSentences = [SavedSentence(clipID: "tokyo-5", savedAt: .now)]
        state.caught = 1
    }
}
