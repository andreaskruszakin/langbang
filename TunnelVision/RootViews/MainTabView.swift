import SwiftUI
import AVFoundation

private enum RootTab: Int { case home = 0, habits = 1, leaderboard = 2, profile = 3 }

struct MainTabView: View {
    @AppStorage("selectedTab") private var selectedTab: Int = RootTab.home.rawValue
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    // Camera + gesture state at TabView owner level so bars move with Home
    @StateObject private var cameraVM = CameraViewModel()
    @State private var dragX: CGFloat = 0
    @State private var isCameraOpen: Bool = false
    @State private var isCapturingHorizontalSwipe: Bool = false
    
    var body: some View {
        ZStack {
            // Real camera always behind; becomes visible as TabView slides right
            CameraCaptureView(
                viewModel: cameraVM,
                onDismiss: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                        isCameraOpen = false
                        dragX = 0
                    }
                },
                requestPermissionOnAppear: false,
                onCloseDragChanged: { deltaX in
                    // As user swipes left to close camera, bring TabView back interactively
                    if isCameraOpen {
                        let clamped = min(0, max(-UIScreen.main.bounds.width, deltaX))
                        // deltaX is negative; convert to positive offset for TabView
                        let offset = -clamped
                        // animate lightly for smoothness
                        withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.9)) {
                            dragX = offset
                        }
                    }
                },
                onCloseDragEnded: { predicted, actual in
                    let width = UIScreen.main.bounds.width
                    let threshold = max(80, width * 0.2)
                    if predicted < -threshold || actual < -threshold {
                        // Completed close: reveal Home
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
                            isCameraOpen = false
                            dragX = 0
                        }
                        if cameraVM.captureSession?.isRunning == true { cameraVM.captureSession?.stopRunning() }
                    } else {
                        // Cancel close, keep camera open
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) { dragX = 0 }
                    }
                }
            )
            .allowsHitTesting(true)

            // Entire TabView moves so nav/tab bars slide with Home
            Group {
                if #available(iOS 26.0, *) {
                    TabView(selection: $selectedTab) {
                        NavigationStack { HomeView(onRequestOpenCamera: openCamera) }
                            .tabItem { Label("Home", systemImage: "house.fill") }
                            .tag(RootTab.home.rawValue)

                        NavigationStack {
                            // TODO: Replace with real Habits screen when available
                            NewVisionView()
                        }
                        .tabItem { Label("Habits", systemImage: "rectangle.stack.fill.badge.plus") }
                        .tag(RootTab.habits.rawValue)

                        NavigationStack {
                            LeaderboardView()
                        }
                        .tabItem { Label("Leaderboard", systemImage: "trophy.fill") }
                        .tag(RootTab.leaderboard.rawValue)

                        NavigationStack { ProfileView() }
                            .tabItem { profileTabItem }
                            .tag(RootTab.profile.rawValue)
                    }
                    .tint(.white)
                    .preferredColorScheme(.dark)
                    .scrollEdgeEffectStyle(.soft, for: .all)
                    .offset(x: selectedTab == RootTab.home.rawValue ? (isCameraOpen ? UIScreen.main.bounds.width : dragX) : 0)
                    .disabled(isCameraOpen)
                    // Let Home scroll normally unless a left-edge swipe is active
                    .allowsHitTesting(!isCapturingHorizontalSwipe)
                } else {
                    TabView(selection: $selectedTab) {
                        NavigationStack { HomeView(onRequestOpenCamera: openCamera) }
                            .tabItem { Label("Home", systemImage: "house.fill") }
                            .tag(RootTab.home.rawValue)

                        NavigationStack {
                            // TODO: Replace with real Habits screen when available
                            NewVisionView()
                        }
                        .tabItem { Label("Habits", systemImage: "rectangle.stack.fill.badge.plus") }
                        .tag(RootTab.habits.rawValue)

                        NavigationStack {
                            LeaderboardView()
                        }
                        .tabItem { Label("Leaderboard", systemImage: "trophy.fill") }
                        .tag(RootTab.leaderboard.rawValue)

                        NavigationStack { ProfileView() }
                            .tabItem { profileTabItem }
                            .tag(RootTab.profile.rawValue)
                    }
                    .tint(.white)
                    .preferredColorScheme(.dark)
                    .offset(x: selectedTab == RootTab.home.rawValue ? (isCameraOpen ? UIScreen.main.bounds.width : dragX) : 0)
                    .disabled(isCameraOpen)
                    // Let Home scroll normally unless a left-edge swipe is active
                    .allowsHitTesting(!isCapturingHorizontalSwipe)
                }
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.9), value: isCameraOpen)
        // Left-edge gesture region only (so normal horizontal scroll works elsewhere)
        .overlay(alignment: .leading) {
            Color.clear
                .frame(width: 28)
                .contentShape(Rectangle())
                .allowsHitTesting(selectedTab == RootTab.home.rawValue && !isCameraOpen)
                .gesture(
                    DragGesture(minimumDistance: 15, coordinateSpace: .local)
                        .onChanged { value in
                            guard selectedTab == RootTab.home.rawValue, !isCameraOpen else { return }
                            if !isCapturingHorizontalSwipe {
                                if abs(value.translation.width) > abs(value.translation.height), value.translation.width > 0 {
                                    isCapturingHorizontalSwipe = true
                                    stopCameraIfRunning()
                                } else { return }
                            }
                            dragX = max(0, value.translation.width)
                        }
                        .onEnded { value in
                            guard isCapturingHorizontalSwipe else { return }
                            let width = UIScreen.main.bounds.width
                            let threshold = max(120, width * 0.25)
                            if value.predictedEndTranslation.width > threshold || dragX > threshold {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                                    isCameraOpen = true
                                    dragX = 0
                                }
                                startCameraIfAuthorized()
                            } else {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { dragX = 0 }
                                stopCameraIfRunning()
                            }
                            isCapturingHorizontalSwipe = false
                        }
                )
        }
        // Block Home's gestures while we're dragging to open the camera
        .overlay(alignment: .center) {
            if isCapturingHorizontalSwipe && selectedTab == RootTab.home.rawValue {
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(true)
            }
        }
        // Tab bar moves with TabView; no separate overlay or bar toggles
        .onChange(of: selectedTab) { newVal in
            if newVal != RootTab.home.rawValue {
                // Leaving Home: close and stop camera
                if isCameraOpen { isCameraOpen = false }
                dragX = 0
                stopCameraIfRunning()
            }
        }
            .onAppear {
            // Ensure camera is not running on launch
            stopCameraIfRunning()
            // Pre-create session graph so first-open shows preview immediately
            cameraVM.prepareSessionIfNeeded()
        }
    }

    private func openCamera() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
            isCameraOpen = true
            dragX = 0
        }
        startCameraIfAuthorized()
    }

    private func startCameraIfAuthorized() {
        if cameraVM.captureSession?.isRunning == true { return }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            DispatchQueue.global(qos: .userInitiated).async {
                cameraVM.startSessionIfNeeded()
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    DispatchQueue.global(qos: .userInitiated).async {
                        cameraVM.startSessionIfNeeded()
                    }
                }
            }
        default:
            break
        }
    }

    private func stopCameraIfRunning() {
        cameraVM.stopSessionIfRunning()
    }

    private var profileTabItem: some View {
        VStack {
            if let urlStr = supabaseManager.userProfile?.profileImageUrl,
               let url = URL(string: urlStr), !urlStr.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image): image.resizable().scaledToFill()
                    default: Image(systemName: "person.crop.circle.fill").resizable().scaledToFill()
                    }
                }
                .frame(width: 24, height: 24)
                .clipShape(Circle())
            } else {
                Image(systemName: "person.crop.circle.fill")
            }
            Text("Profile")
        }
    }
}

// MARK: - iOS 26 scroll edge effect (soft) with safe fallback
private extension View {
    @ViewBuilder
    func applySoftScrollEdgeEffectIfAvailable() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .all)
        } else {
            self
        }
    }
}

private struct LeaderboardPlaceholder: View {
    var body: some View {
        Text("Leaderboard")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
    }
}

#Preview {
    MainTabView()
        .environmentObject(SupabaseManager.shared)
} 
