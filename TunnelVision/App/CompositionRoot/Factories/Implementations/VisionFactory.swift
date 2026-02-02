import Foundation

@MainActor
final class VisionFactory: VisionViewModelFactory {
    private let visionFacade: VisionFacadeProtocol
    
    var visionService: VisionServiceProtocol {
        visionFacade.service
    }
    
    init(visionFacade: VisionFacadeProtocol) {
        self.visionFacade = visionFacade
    }
    
    func makeVisionPickerViewModel(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?
    ) -> VisionPickerViewModel {
        VisionPickerViewModel(
            mode: mode,
            initialName: initialName,
            initialEmoji: initialEmoji,
            userId: userId,
            service: visionFacade.service
        )
    }
}
