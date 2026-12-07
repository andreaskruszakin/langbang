import SwiftUI

/// The three first-run variants that sit beside today's onboarding until one is picked.
/// Launch with `-demoOnboarding -firstRun A` (or B, C); without `-firstRun` the app shows the
/// current onboarding, which stays the default.
enum FirstRunVariant: String, CaseIterable, Identifiable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .a: "Pick from the wall"
        case .b: "One habit, written as a sentence"
        case .c: "Two questions that pay back"
        }
    }
}

/// What a variant may ask the system for. The app layer fills these in, so the variants stay
/// free of system frameworks and the UI tests run the same code a person does.
struct FirstRunServices {
    /// Asks for notification permission and says whether it was given.
    var requestNotifications: () async -> Bool
    /// Asks for Screen Time access and says whether it was given. A simulator always says no.
    var requestScreenTime: () async -> Bool
    /// Stores the habits and opens Today with them.
    var finish: (FirstRunResult) async -> Void
}

/// Shows one variant and, in debug builds, lets the person restart the first run in another
/// variant from its first screen.
struct FirstRunHost: View {
    let services: FirstRunServices
    @State private var variant: FirstRunVariant
    /// Changing this throws away the variant's state, so a switch always starts at step one.
    @State private var runId = UUID()

    init(variant: FirstRunVariant, services: FirstRunServices) {
        self.services = services
        _variant = State(initialValue: variant)
    }

    var body: some View {
        Group {
            switch variant {
            case .a: FirstRunWallVariant(services: services)
            case .b: FirstRunSentenceVariant(services: services)
            case .c: FirstRunQuestionsVariant(services: services)
            }
        }
        .id(runId)
        .environment(\.firstRunSwitch, FirstRunSwitch(current: variant) { next in
            variant = next
            runId = UUID()
        })
        .preferredColorScheme(.dark)
    }
}

/// Restarts the first run in another variant. Only the debug switcher reads it.
struct FirstRunSwitch {
    let current: FirstRunVariant
    let select: (FirstRunVariant) -> Void
}

extension EnvironmentValues {
    @Entry var firstRunSwitch: FirstRunSwitch?
    /// True when the person has habits on this phone and no account yet, so Today offers to
    /// save them.
    @Entry var offersHabitSave: Bool = false
}
