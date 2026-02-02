import Foundation

@MainActor
final class VisionFactory: VisionViewModelFactory {
    var visionService: VisionService {
        _visionService
    }
    
    private let _visionService: VisionService
    
    init(visionService: VisionService) {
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
