import SwiftUI
import RiveRuntime

/// Sheet displaying detailed streak information with calendar and share functionality.
struct StreakDetailSheet: View {
    @State private var viewModel: StreakDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showShareSheet = false
    @State private var flameAnimation = RiveViewModel(fileName: "flame_animationff")
    
    /// Golden streak color matching the app's design
    private let streakColor = Color(red: 1.0, green: 0.84, blue: 0.0)
    
    /// Gradient for streak text
    private var streakGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1, green: 0.72, blue: 0.26),
                Color(red: 1, green: 0.91, blue: 0.52)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    init(streakCount: Int, factory: PresentationDependencyFactory) {
        _viewModel = State(initialValue: factory.profile.makeStreakDetailViewModel(streakCount: streakCount))
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Flame + Streak Number
                    streakHeader
                    
                    // Calendar
                    StreakCalendarView(viewModel: viewModel)

                    // Reward quote collection
                    StreakRewardCollectionSection(
                        items: viewModel.rewardCollectionItems,
                        isLoading: viewModel.isCollectionLoading
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 40)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.11, blue: 0.07),
                        .black
                    ],
                    startPoint: .top,
                    endPoint: .center
                )
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showShareSheet) {
            shareSheet
        }
        .task {
            await viewModel.loadIfNeeded()
        }
    }
    
    // MARK: - Streak Header
    
    private var streakHeader: some View {
        VStack(spacing: 0) {
            // Flame animation with streak number overlay
            ZStack {
                flameAnimation.view()
                    .frame(width: 80, height: 100)
                    .allowsHitTesting(false)
                    .onAppear {
                        // This asset is visually useful, but running the live Rive animation
                        // inside the sheet spikes CPU on the habit screen path.
                        flameAnimation.stop()
                    }
                
                Text("\(viewModel.streakCount)")
                    .font(.system(size: 40, weight: .black))
                    .foregroundStyle(streakGradient)
                    .blendMode(.screen)
                    .offset(y: 28)
            }
            
            // DAY STREAK label
            Text("DAY STREAK")
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(streakGradient)
                .tracking(0)
            
            // Subtitle
            Text("Days in a row in flow with Tunnelvision")
                .font(.subheadline)
                .foregroundStyle(streakGradient)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 20)
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            shareButton
        }
    }
    
    private var shareButton: some View {
        Button(action: { showShareSheet = true }) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
        }
    }
    
    // MARK: - Share Sheet
    
    private var shareSheet: some View {
        ShareSheetView(
            items: [viewModel.generateShareContent()]
        )
    }
}

// MARK: - Share Sheet Helper

/// UIKit wrapper for share sheet
struct ShareSheetView: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Preview

#Preview {
    let factory = MockAppContainer()
    StreakDetailSheet(streakCount: 96, factory: factory)
        .preferredColorScheme(.dark)
}
