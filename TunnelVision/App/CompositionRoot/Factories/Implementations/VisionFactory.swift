import Foundation

@MainActor
final class VisionFactory: VisionViewModelFactory {
    var visionService: VisionServiceProtocol {
        _visionService
    }
    
    private let _visionService: VisionServiceProtocol
    
    init(visionService: VisionServiceProtocol) {
        self._visionService = visionService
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
            service: visionService
        )
    }
}
