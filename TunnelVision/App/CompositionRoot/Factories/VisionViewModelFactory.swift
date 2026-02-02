import Foundation

@MainActor
protocol VisionViewModelFactory {
    var visionService: VisionService { get }
    func makeVisionPickerViewModel(mode: VisionPickerViewModel.Mode, initialName: String, initialEmoji: String, userId: UUID?) -> VisionPickerViewModel
}
