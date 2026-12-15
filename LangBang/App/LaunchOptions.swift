import Foundation

/// Launch arguments for screenshots, recordings and UI tests. None of them ship in a release flow.
///
///   -reset                 start from a clean device: no topics, no words
///   -topics food,tokyo     skip the picker with these topics
///   -seedWords             a few words at every level and some EXP, so Your words has content
///   -afterIntro            begin with the first です round completed, for second-round checks
///   -words                 open the word cards over Watch
///   -talk                  open on the Talk tab
///   -jump tests            start the feed at one state of the round: clip (past the cards),
///                          landscape, tests, end, or legendary (end, with the first tested word
///                          starting Epic so the round end brings it to Legendary)
///   -dictionary            open the dictionary on the first clip's first word
///   -dictionaryAt real-12:4  open the dictionary on this clip's token, over the first page
///   -dictionaryTab kanji   open the dictionary on this tab: meaning, japanese, kanji or grammar
///   -seed 7                fix the order of test answers
///   -freezeAt 2.2          pause the first clip at this second (deterministic stills)
///   -clipID real-15        choose the clip for -jump landscape
///   -manual                start with hands-free off, so a gesture stays on the same clip
///   -muted                 no sound
///   -onboardingStep 2      open onboarding on this step: 0 hello, 1 language, 2 level, 3 check,
///                          4 why, 5 good news, 6 how it works, 7 topics, 8 daily, 9 building,
///                          10 result, 11 reviews, 12 reminder, 13 ready
///   -seedDays 4            practised 4 days in a row up to yesterday, plus an older run
///   -settings              open the Settings tab
///   -days                  open the calendar of days from Progress (with -progress)
///   -progress              open Progress over the feed
///   -seedAwards            put a few stickers on the shelf
///   -sticker fiveInARow    land this sticker over the feed a few seconds after launch (any Award
///                          raw value; fiveInARow, tenInARow and twentyFiveInARow take -count)
///   -count 10              the clips-in-a-row number for -sticker
///   -traceHaptics          write each card haptic to a hidden `haptic-trace` line for UI tests
///   -reduceMotion          play the word cards as Reduce Motion does, whatever the phone says
///   -markRight             name each test's right answer `answer-N-right`, so a UI test can pick it
///   -talkBang demo         Talk plays Bang without a call: `demo` loops idle, listening and
///                          speaking, and `idle`, `listening` or `speaking` holds one of them
struct LaunchOptions {
    let reset: Bool
    let topics: [String]?
    let seedWords: Bool
    let afterIntro: Bool
    let openWords: Bool
    let openTalk: Bool
    let openProgress: Bool
    let jump: String?
    let openDictionary: Bool
    /// `-dictionaryAt`: a clip id and a token index in it.
    let dictionaryAt: (clip: String, token: Int)?
    let dictionaryTab: String?
    /// `-more`: open the clip controls for the still of the hands-free switch.
    let openMore: Bool
    let seed: UInt64?
    let freezeAt: Double?
    let clipID: String?
    let manual: Bool
    let muted: Bool
    let onboardingStep: Int?
    let seedDays: Int?
    let openSettings: Bool
    let openDays: Bool
    let seedAwards: Bool
    let sticker: Award?
    let stickerCount: Int?
    let talkBang: String?
    let traceHaptics: Bool
    let reduceMotion: Bool
    let markRight: Bool

    static let current = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)

    init(arguments: [String]) {
        func value(_ flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        reset = arguments.contains("-reset")
        topics = value("-topics")?.split(separator: ",").map(String.init)
        seedWords = arguments.contains("-seedWords")
        afterIntro = arguments.contains("-afterIntro")
        openWords = arguments.contains("-words")
        openTalk = arguments.contains("-talk")
        openProgress = arguments.contains("-progress") || arguments.contains("-days")
        jump = value("-jump")
        openDictionary = arguments.contains("-dictionary")
        dictionaryAt = value("-dictionaryAt").flatMap { at in
            let parts = at.split(separator: ":")
            guard parts.count == 2, let token = Int(parts[1]) else { return nil }
            return (String(parts[0]), token)
        }
        dictionaryTab = value("-dictionaryTab")
        openMore = arguments.contains("-more")
        seed = value("-seed").flatMap(UInt64.init)
        freezeAt = value("-freezeAt").flatMap(Double.init)
        clipID = value("-clipID")
        manual = arguments.contains("-manual")
        muted = arguments.contains("-muted")
        onboardingStep = value("-onboardingStep").flatMap(Int.init)
        seedDays = value("-seedDays").flatMap(Int.init)
        openSettings = arguments.contains("-settings")
        openDays = arguments.contains("-days")
        seedAwards = arguments.contains("-seedAwards")
        sticker = value("-sticker").flatMap(Award.init(rawValue:))
        stickerCount = value("-count").flatMap(Int.init)
        talkBang = value("-talkBang")
        traceHaptics = arguments.contains("-traceHaptics")
        reduceMotion = arguments.contains("-reduceMotion")
        markRight = arguments.contains("-markRight")
    }
}
