import Foundation

@MainActor
protocol VisionViewModelFactory {
    var visionService: VisionServiceProtocol { get }
    func makeVisionPickerViewModel(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        initialColorHex: String?,
        userId: UUID?
    ) -> VisionPickerViewModel
}
