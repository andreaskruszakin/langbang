import Foundation

/// Every line onboarding says, in the voice called "On the nose" (ONBOARDING.md, "Copy"). The screens
/// read from here and hold no copy of their own, so a change of voice is an edit to this file.
enum OnboardingCopy {
    enum Hello {
        static let title = "Language learning with benefits"
        static let subtitle = "Real people, real sentences, one new word at a time. No drills. No strings."
        static let button = "Let’s bang"
    }

    enum LanguageStep {
        static let title = "Who do you want to get to know?"
        static let subtitle = "Japanese is ready now. The others are still getting dressed."
        static let soon = "Soon"
    }

    enum LevelStep {
        static let title = "How far have you two gone?"
        static let subtitle = "No judgement. We check in a second."
    }

    enum Check {
        static let title = "Prove it"
        static let subtitle = "Six words, easiest first. We stop at your first miss."
        static let skip = "Skip, we just met"
        static func counter(_ number: Int, of total: Int) -> String { "Word \(number) of \(total)" }
        static let question = ("What does ", " mean?")
    }

    enum Why {
        static let title = "What’s it for?"
        static let subtitle = "Pick any. Your first clips follow."
    }

    enum GoodNews {
        static let small = "You’re not bad at languages."
        /// The small card for a learner who picked "It's getting serious".
        static let smallSerious = "You already know the hard part."
        static let lead = "Good news."
        static let line = ("Drills are boring. ", "Here you only watch.")
    }

    /// How it works: one round in three rows, each beside a small moving picture.
    enum HowItWorks {
        static let title = "Here’s how it goes down"
        static let rows = [
            ("Meet one new word", "It lands on a card, and the card is yours to keep."),
            ("Watch it in action", "Short clips you can follow, with your word in them. They repeat until you swipe on."),
            ("Prove it stuck", "Five quick checks. Get one right and that word moves up a level."),
        ]
        static let fine = "That’s one round. About two minutes."
        static let button = "Got it"
        /// The word the pictures use: its reading, how it shows in a clip, and its meaning.
        static let sample = (word: "最高", reading: "saikō ni", inClip: "最高に", meaning: "supremely")
    }

    enum Topics {
        static let title = "What are you into?"
        static let subtitle = "Pick one or two. We won’t tell."
        static func soon(_ name: String) -> String { "\(name), soon" }
    }

    enum Daily {
        static let title = "How long can you last?"
        static let subtitle = "Short and every day beats long and once a week."

        static func name(_ goal: DailyGoal) -> String {
            switch goal {
            case .one: "A quickie"
            case .three: "A proper session"
            case .six: "All night"
            }
        }

        /// "3 rounds, about 6 minutes". Ready reads the same line back.
        static func detail(_ goal: DailyGoal) -> String { "\(goal.label), about \(goal.minutes) minutes" }
    }

    enum Building {
        static let lines = ["Sizing you up", "Picking your first word", "Lining up your clips", "Getting you in the mood"]
    }

    enum ResultStep {
        /// One new word a round, about 30 days a month.
        static func title(_ goal: DailyGoal) -> String {
            "\(goal.label) a day is \(goal.rounds * 30) new words a month"
        }
        static let subtitle = "Each one comes back in ten more clips, so it stays."
        static let button = "I can do that"
        static let axis = "Words that stay"
        static let span = "30 days"
        static let spaced = "Meeting a word again in clips"
        static let cramming = "Cramming"
        static func fine(_ goal: DailyGoal) -> String { "One new word a round, \(goal.label) a day." }
    }

    enum Reviews {
        static let title = "Everyone’s doing it"
    }

    enum Reminder {
        static let title = "Want us to text you?"
        static let subtitle = "One message a day, at the time you pick. Your phone asks first."
        static func button(_ time: String) -> String { "Text me at \(time)" }
        static let skip = "Not now"
        static let app = "LangBang"
        static let now = "now"
    }

    enum Ready {
        static let title = "Ready to bang?"
        static let subtitle = "Your first word is face down. Flip it."
        static let button = "Bang"
        static let learning = "Learning"
        static let startingFrom = "Starting from"
        static let eachDay = "Each day"
        static let reminder = "Reminder"
        static let noReminder = "Off"
    }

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

    /// The five answers on Why, in order, and the stored reason each one is.
    static let reasons: [(reason: LearningReason, label: String)] = [
        (.travel, "A trip"),
        (.anime, "Anime with no subtitles"),
        (.people, "Someone special"),
        (.work, "Work"),
        (.curious, "The thrill of it"),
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
}
