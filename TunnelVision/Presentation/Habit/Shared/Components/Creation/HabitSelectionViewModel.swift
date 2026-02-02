import Foundation
import Observation

@MainActor
@Observable
final class HabitSelectionViewModel {
    private let availabilityProvider: AIModelAvailabilityProviding
    var aiAvailability: AIModelAvailability = .notSupported

    init(availabilityProvider: AIModelAvailabilityProviding) {
        self.availabilityProvider = availabilityProvider
    }

    func updateAvailability() {
        aiAvailability = availabilityProvider.currentAvailability()
    }
}
