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
///   -onboardingStep 2      open onboarding on this step (0 welcome ... 4 try it)
///   -triedWord             on the try-it step, show the card as if the word was tapped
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
    }
}
