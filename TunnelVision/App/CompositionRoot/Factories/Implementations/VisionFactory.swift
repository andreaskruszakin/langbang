import Foundation

@MainActor
final class VisionFactory: VisionViewModelFactory {
    private let visionFacade: VisionFacadeProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let habitEventsBus: HabitEventsBusType
    
    var visionService: VisionServiceProtocol {
        visionFacade.service
    }
    
    init(
        visionFacade: VisionFacadeProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        habitEventsBus: HabitEventsBusType
    ) {
        self.visionFacade = visionFacade
        self.subscriptionManager = subscriptionManager
        self.keyboardDismisser = keyboardDismisser
        self.habitEventsBus = habitEventsBus
    }
    
    func makeVisionPickerViewModel(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        initialColorHex: String?,
        userId: UUID?
    ) -> VisionPickerViewModel {
        VisionPickerViewModel(
            mode: mode,
            initialName: initialName,
            initialEmoji: initialEmoji,
            initialColorHex: initialColorHex,
            userId: userId,
            service: visionFacade.service,
            subscriptionManager: subscriptionManager,
            keyboardDismisser: keyboardDismisser,
            habitEventsBus: habitEventsBus
        )
    }
}
