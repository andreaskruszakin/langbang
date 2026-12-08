import Foundation

/// Launch arguments for screenshots, recordings and UI tests. None of them ship in a release flow.
///
///   -reset                 start from a clean device: no topics, nothing saved
///   -topics food,tokyo     skip the picker with these topics
///   -seedSaved             save a few words up front so the Saved list has content
///   -tab saved             open on the Saved tab (or talk for the Talk tab)
///   -openCard              open the word card for the first clip's new word after launch
///   -freezeAt 2.2          pause the first clip at this second (deterministic stills)
///   -muted                 no sound
///   -onboardingStep 2      open onboarding on this step: 0 welcome, 1 language, 2 level, 3 why,
///                          4 topics, 5 daily goal, 6 your plan, 7 reminder, 8 try it
///   -triedWord             on the try-it step, show the card as if the word was tapped
///   -seedDays 4            practised 4 days in a row up to yesterday, plus an older run
///   -settings              open Settings from the Saved tab (with -tab saved)
///   -days                  open the calendar of days from the Saved tab (with -tab saved)
///   -seedAwards            put a few stickers on the shelf
///   -sticker fiveInARow    land this sticker over the feed a few seconds after launch (any Award
///                          raw value; fiveInARow, tenInARow and twentyFiveInARow take -count)
///   -count 10              the clips-in-a-row number for -sticker
///   -talkBang 1            Talk shows the glass bang character instead of the orb (prototype);
///                          `demo` loops idle, listening and speaking with fake loudness, and
///                          `idle`, `listening` or `speaking` holds one of them
struct LaunchOptions {
    let reset: Bool
    let topics: [String]?
    let seedSaved: Bool
    let startOnSaved: Bool
    let startOnTalk: Bool
    let openCard: Bool
    let freezeAt: Double?
    let muted: Bool
    let onboardingStep: Int?
    let triedWord: Bool
    let seedDays: Int?
    let openSettings: Bool
    let openDays: Bool
    let seedAwards: Bool
    let sticker: Award?
    let stickerCount: Int?
    let talkBang: String?

    static let current = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)

    init(arguments: [String]) {
        func value(_ flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        reset = arguments.contains("-reset")
        topics = value("-topics")?.split(separator: ",").map(String.init)
        seedSaved = arguments.contains("-seedSaved")
        startOnSaved = value("-tab") == "saved"
        startOnTalk = value("-tab") == "talk"
        openCard = arguments.contains("-openCard")
        freezeAt = value("-freezeAt").flatMap(Double.init)
        muted = arguments.contains("-muted")
        onboardingStep = value("-onboardingStep").flatMap(Int.init)
        triedWord = arguments.contains("-triedWord")
        seedDays = value("-seedDays").flatMap(Int.init)
        openSettings = arguments.contains("-settings")
        openDays = arguments.contains("-days")
        seedAwards = arguments.contains("-seedAwards")
        sticker = value("-sticker").flatMap(Award.init(rawValue:))
        stickerCount = value("-count").flatMap(Int.init)
        talkBang = value("-talkBang")
    }
}
