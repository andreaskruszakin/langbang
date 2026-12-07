import SwiftUI

/// What the first run may ask the system for. The app layer fills these in, so the first run
/// stays free of system frameworks and the UI tests run the same code a person does.
struct FirstRunServices {
    /// Asks for notification permission and says whether it was given.
    var requestNotifications: () async -> Bool
    /// Stores the habit and opens Today with it.
    var finish: (FirstRunResult) async -> Void
}

extension EnvironmentValues {
    /// True when the person has habits on this phone and no account yet, so Today offers to
    /// save them.
    @Entry var offersHabitSave: Bool = false
}
