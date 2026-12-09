import Foundation

/// Every line onboarding says, in voice A, "Bang talks back" (ONBOARDING.md, "Fun pass"), picked by
/// Andreas on 09-12-2026. The screens read from here and hold no copy of their own, so a change of
/// voice is an edit to this file. Suggestive, never explicit.
///
/// On the question screens the small line under a headline is Bang's: `say` is what he says as the
/// screen arrives and `answers` what he says back to each pick.
enum OnboardingCopy {
    enum Hello {
        static let title = "Language learning with benefits"
        static let subtitle = "Real people, real sentences, one new word at a time. No drills. No strings."
        static let button = "Let’s bang"
        static let wordmark = "LangBang"
    }

    enum LanguageStep {
        static let title = "Who’s your type?"
        static let say = "Japanese is ready. The others are still getting dressed."
        static let soon = "Soon"
        static let picked = "Good taste."
        static let notReady = "Patience. Still getting dressed."
    }

    enum LevelStep {
        static let title = "How far have you two gone?"
        static let say = "No judgement. I’ll check anyway."

        static func answer(_ choice: LevelChoice) -> String {
            switch choice {
            case .justMet: "Fresh. I like fresh."
            case .fewWords: "So you’ve flirted."
            case .conversation: "Look at you two."
            case .serious: "Should I leave you two alone?"
            }
        }
    }

    enum Check {
        static let title = "Prove it"
        static let say = "Six words, easiest first. I stop at your first miss."
        static let skip = "Skip, we just met"
        static let right = "Oh, you do know things."
        static let wrong = "Close. We’ll fix that."
        static func counter(_ number: Int, of total: Int) -> String { "Word \(number) of \(total)" }
        static let question = ("What does ", " mean?")
    }

    enum Why {
        static let title = "What’s got you so keen?"
        static let say = "Pick any. I’ll line up bangs to match."
    }

    enum GoodNews {
        static let small = "You’re not bad at languages."
        /// The small card for a learner who picked "It's getting serious".
        static let smallSerious = "You already know the hard part."
        static let lead = "Good news."
        static let line = ("You were bored. ", "Here you only watch.")
    }

    /// How it works: one round in three rows, each beside a small moving picture.
    enum HowItWorks {
        static let title = "Here’s how it goes down"
        static let say = "That’s one round. Two minutes, tops."
        static let rows = [
            ("Meet one new word", "It lands on a card, and the card is yours to keep."),
            ("Watch it in action", "Short clips called bangs, each with your word in it. They play one after another, no tapping."),
            ("Prove it stuck", "Five quick checks. Get one right and that word moves up a level."),
        ]
        static let button = "Got it"
        /// The word the pictures use: its reading, how it shows in a clip, and its meaning.
        static let sample = (word: "最高", reading: "saikō ni", inClip: "最高に", meaning: "supremely")
    }

    enum Topics {
        static let title = "What are you into?"
        static let say = "Pick one or two. I won’t tell."
        static func soon(_ name: String) -> String { "\(name), soon" }
        static let notReady = "Soon. I’m working on it."

        /// Bang's answer to a topic, by its id in clips.json. A topic added later gets the general one.
        static func answer(_ id: String) -> String {
            switch id {
            case "food": "Hungry. Same."
            case "tokyo": "City type. Noted."
            case "travel": "Window seat. Obviously."
            default: "Called it."
            }
        }
    }

    enum Daily {
        static let title = "How long can you last?"
        static let say = "Little and often beats one long night."

        static func name(_ goal: DailyGoal) -> String {
            switch goal {
            case .one: "A quickie"
            case .three: "A proper session"
            case .six: "All night"
            }
        }

        /// "3 rounds, about 6 minutes". Ready reads the same line back.
        static func detail(_ goal: DailyGoal) -> String { "\(goal.label), about \(goal.minutes) minutes" }

        static func answer(_ goal: DailyGoal) -> String {
            switch goal {
            case .one: "In and out. Respect."
            case .three: "Now we’re talking."
            case .six: "Stamina. Noted."
            }
        }
    }

    enum Building {
        static let lines = ["Sizing you up", "Picking your first word", "Lining up your bangs", "Getting you in the mood"]
    }

    enum ResultStep {
        /// A joke, the same for everyone: nothing measures it (ONBOARDING.md, "Copy, voice A").
        static let readiness = 92
        static func title(percent: Int) -> (before: String, number: String, after: String) {
            ("You’re ", "\(percent)%", " ready to bang Japanese")
        }
        /// "The other 8% is showing up. 3 rounds a day is 90 new words a month."
        static func say(_ goal: DailyGoal) -> String {
            "The other \(100 - readiness)% is showing up. \(goal.label) a day is \(goal.wordsPerMonth) new words a month."
        }
        static let button = "I can do that"
        static let axis = "Words that stay"
        static let span = "30 days"
        static let spaced = "Meeting a word again in bangs"
        static let cramming = "Cramming"
        static func fine(_ goal: DailyGoal) -> String { "One new word a round, \(goal.label) a day." }
    }

    enum Reviews {
        static let title = "Everyone’s doing it"
        static let say = "Don’t take my word for it."
    }

    enum Reminder {
        static let title = "Want me to text you?"
        static let say = "Once a day, at the time you pick. I’m not clingy."
        static func button(_ time: String) -> String { "Text me at \(time)" }
        static let skip = "Not now"
        static let skipped = "Playing hard to get. Fine."
        static let app = "LangBang"
        static let now = "now"
    }

    enum Ready {
        static let title = "Ready to bang?"
        static let say = "Your first word is face down. Flip it."
        static let button = "Bang"
        static let start = "Start watching"
        static let learning = "Learning"
        static let startingFrom = "Starting from"
        static let eachDay = "Each day"
        static let reminder = "Reminder"
        static let noReminder = "Off"

        /// What Bang says once the card is turned over. The joke only works for 最高, "the best";
        /// any other first word gets its meaning and nothing more.
        static func flipped(word: String, meaning: String) -> String {
            word == "最高" ? "最高. It means the best. So are you." : "\(word). It means \(meaning)."
        }
    }

    /// The main button tapped before anything is picked.
    static let asleep = "Pick one first. I’ll wait."
    /// Tapping Bang, in turn.
    static let pokes = ["Hey. Buy me a drink first.", "Careful. I bite.", "Again."]
    static let bang = "Bang"

    static let continueButton = "Continue"
    static let back = "Back"

    /// The four answers on Level, in order, and the stored level each one sets.
    static func level(_ choice: LevelChoice) -> String {
        switch choice {
        case .justMet: "We just met"
        case .fewWords: "A few words in"
        case .conversation: "We can hold a conversation"
        case .serious: "It’s getting serious"
        }
    }

    /// The five answers on Why, in order, the stored reason each one is, its icon and Bang's answer.
    static let reasons: [(reason: LearningReason, label: String, icon: LBIcon, answer: String)] = [
        (.travel, "A trip", .trip, "Pack light. Bring verbs."),
        (.anime, "Anime with no subtitles", .anime, "A person of culture."),
        (.people, "Someone special", .crush, "Ooh. Who?"),
        (.work, "Work", .work, "Sure. “Work.”"),
        (.curious, "The thrill of it", .streak, "My kind of trouble."),
    ]
}

/// Level's four answers. The app stores three levels, so the last two both set `.getBy`; Good news
/// still tells "It's getting serious" apart.
enum LevelChoice: String, CaseIterable, Identifiable {
    case justMet, fewWords, conversation, serious
    var id: String { rawValue }

    var level: Level {
        switch self {
        case .justMet: .new
        case .fewWords: .some
        case .conversation, .serious: .getBy
        }
    }

    /// One to four small bangs.
    var icon: LBIcon {
        switch self {
        case .justMet: .lv1
        case .fewWords: .lv2
        case .conversation: .lv3
        case .serious: .lv4
        }
    }
}

extension DailyGoal {
    /// The bolt, the clock or the moon on Daily.
    var onboardIcon: LBIcon {
        switch self {
        case .one: .quick
        case .three: .session
        case .six: .night
        }
    }
}
