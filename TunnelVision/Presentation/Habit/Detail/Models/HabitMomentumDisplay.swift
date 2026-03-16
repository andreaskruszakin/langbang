import Foundation

struct HabitMomentumDisplay: Equatable {
    struct AnimationState: Equatable {
        let initialMomentumCount: Int
        let momentumCount: Int
        let initialTone: Tone
        let tone: Tone
        let animationStyle: AnimationStyle
    }

    enum AnimationStyle: Equatable {
        case steady
        case increase
        case decrease
    }

    enum Tone: Equatable {
        case active
        case muted
    }

    var momentumCount: Int
    var completionsCount: Int
    var initialMomentumCount: Int
    var initialTone: Tone
    var tone: Tone
    var animationStyle: AnimationStyle
    var sharedWeekDisplay: HabitBuddyUpDisplay?
    var dayDisplays: [HabitMomentumDayDisplay]
    
    var animationState: AnimationState {
        AnimationState(
            initialMomentumCount: initialMomentumCount,
            momentumCount: momentumCount,
            initialTone: initialTone,
            tone: tone,
            animationStyle: animationStyle
        )
    }
}

struct HabitMomentumDayDisplay: Equatable, Identifiable {
    enum State: Equatable {
        case completed
        case current
        case upcoming
        case inactive
    }

    let id: Int
    let label: String
    let state: State
}
