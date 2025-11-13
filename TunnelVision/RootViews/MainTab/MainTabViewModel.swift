import SwiftUI

enum MainTab: Int, CaseIterable {
    case home = 0
    case habits = 1
    case leaderboard = 2
    case profile = 3
}

@MainActor
final class MainTabViewModel: ObservableObject {
    @Published var selectedTab: Int
    @Published var isCameraOpen: Bool = false
    @Published var dragOffset: CGFloat = 0
    @Published var isCapturingSwipe: Bool = false

    init(selectedTab: Int = MainTab.home.rawValue) {
        self.selectedTab = selectedTab
    }

    // MARK: - Tab Handling
    func updateSelectedTab(_ tab: Int, onCloseCamera: () -> Void) {
        selectedTab = tab
        if tab != MainTab.home.rawValue {
            closeCameraIfNeeded(onCloseCamera: onCloseCamera)
        }
    }

    // MARK: - Camera Lifecycle
    func openCamera(onStartCamera: () -> Void) {
        isCameraOpen = true
        dragOffset = 0
        onStartCamera()
    }

    func closeCamera(onStopCamera: () -> Void) {
        isCameraOpen = false
        dragOffset = 0
        onStopCamera()
    }

    func prepareCamera(onPrepare: () -> Void) {
        dragOffset = 0
        isCameraOpen = false
        onPrepare()
    }

    private func closeCameraIfNeeded(onCloseCamera: () -> Void) {
        if isCameraOpen {
            isCameraOpen = false
        }
        dragOffset = 0
        onCloseCamera()
    }

    // MARK: - Home Edge Gesture (Open Camera)
    func handleHomeDragChanged(_ value: DragGesture.Value, onPrepareCamera: () -> Void) {
        guard selectedTab == MainTab.home.rawValue, !isCameraOpen else { return }

        if !isCapturingSwipe {
            if abs(value.translation.width) > abs(value.translation.height), value.translation.width > 0 {
                isCapturingSwipe = true
                onPrepareCamera()
            } else {
                return
            }
        }

        dragOffset = max(0, value.translation.width)
    }

    // MARK: - Camera Close Gesture
    func handleCameraCloseDragChanged(deltaX: CGFloat) {
        guard isCameraOpen else { return }
        let width = UIScreen.main.bounds.width
        let clamped = min(0, max(-width, deltaX))
        let offset = -clamped
        dragOffset = offset
    }

    func completeHomeDrag(shouldOpen: Bool, onStartCamera: () -> Void, onStopCamera: () -> Void) {
        guard isCapturingSwipe else { return }
        if shouldOpen {
            isCameraOpen = true
            dragOffset = 0
            onStartCamera()
        } else {
            dragOffset = 0
            onStopCamera()
        }
        isCapturingSwipe = false
    }

    func completeCameraClose(shouldClose: Bool, onStopCamera: () -> Void) {
        guard isCameraOpen else {
            dragOffset = 0
            return
        }
        if shouldClose {
            isCameraOpen = false
            dragOffset = 0
            onStopCamera()
        } else {
            dragOffset = 0
        }
    }
}

