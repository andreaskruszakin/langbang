import SwiftUI
import FamilyControls

@MainActor
@Observable
final class HabitAppPickerViewModel {
    var isAuthorized = false
    var isRequestingAuth = false
    var authError: String?

    private let authorizationService: ScreenTimeAuthorizationServiceProtocol

    init(authorizationService: ScreenTimeAuthorizationServiceProtocol) {
        self.authorizationService = authorizationService
    }

    func checkAuthorization() async {
        isAuthorized = authorizationService.authorizationStatus == .approved
    }

    func requestAuthorization() async {
        isRequestingAuth = true
        authError = nil

        do {
            try await authorizationService.requestAuthorization()
            isAuthorized = authorizationService.authorizationStatus == .approved
            if !isAuthorized {
                authError = "Screen Time access was denied. Please enable it in Settings > Screen Time."
            }
        } catch {
            authError = error.localizedDescription
        }

        isRequestingAuth = false
    }
}

/// Sheet for selecting apps to block for a specific habit.
/// Shows a list of selected apps with option to add/remove via FamilyActivityPicker.
struct HabitAppPickerSheet: View {
    @Binding var selection: FamilyActivitySelection
    let habitName: String
    let habitId: UUID?
    let onSave: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: HabitAppPickerViewModel
    @State private var showSystemPicker = false
    
    private let maxApps = 50
    
    // MARK: - Computed Properties
    
    private var totalSelectedCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count
    }
    
    private var hasSelectedApps: Bool {
        !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty
    }
    
    // MARK: - Init
    
    init(
        selection: Binding<FamilyActivitySelection>,
        habitName: String,
        factory: PresentationDependencyFactory,
        habitId: UUID? = nil,
        onSave: @escaping () -> Void
    ) {
        self._selection = selection
        self.habitName = habitName
        self.habitId = habitId
        self.onSave = onSave
        _viewModel = State(initialValue: factory.habits.makeHabitAppPickerViewModel())
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .background(DSColors.surfaceElevated.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .tint(.white)
        .task { await viewModel.checkAuthorization() }
        .familyActivityPicker(isPresented: $showSystemPicker, selection: $selection)
    }
    
    // MARK: - Content
    
    @ViewBuilder
    private var content: some View {
        if viewModel.isRequestingAuth {
            LoadingView(message: "Requesting permission...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.authError {
            ScreenTimeAuthDeniedView(errorMessage: error)
        } else if viewModel.isAuthorized {
            authorizedContent
        } else {
            ScreenTimeAuthRequiredView(onRequestAuth: {
                Task { await viewModel.requestAuthorization() }
            })
        }
    }
    
    private var authorizedContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                BlockedAppsHeader(habitName: habitName)
                appsSection

                if !hasSelectedApps {
                    AddAppsPlaceholderCard(onTap: { showSystemPicker = true })
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 16)
            .animation(.easeInOut(duration: 0.25), value: selectionIdentifier)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            doneButton
        }
    }
    
    // MARK: - Apps Section
    
    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockedAppsSectionHeader(
                selectedCount: totalSelectedCount,
                maxApps: maxApps,
                onAddRemove: { showSystemPicker = true }
            )
            
            if hasSelectedApps {
                SelectedAppsList(selection: selection)
                    // Force re-render when selection changes
                    .id(selectionIdentifier)
            }
        }
    }
    
    /// Unique identifier for the current selection state to force view updates.
    private var selectionIdentifier: Int {
        var hasher = Hasher()
        hasher.combine(selection.applicationTokens)
        hasher.combine(selection.categoryTokens)
        return hasher.finalize()
    }
    
    // MARK: - Done Button
    
    private var doneButton: some View {
        VStack(spacing: 0) {
            ActionButton(title: "Done", style: .blue) {
                onSave()
                dismiss()
            }
            .padding(.horizontal, 16)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [
                    DSColors.surfaceElevated.opacity(0),
                    DSColors.surfaceElevated.opacity(0.8),
                    DSColors.surfaceElevated,
                    DSColors.surfaceElevated
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .fontWeight(.semibold)
            }
            .accessibilityLabel("Close")
        }
    }
}

// MARK: - Previews

#Preview("Default") {
    let factory = MockAppContainer()
    return HabitAppPickerSheet(
        selection: .constant(FamilyActivitySelection()),
        habitName: "Morning Run",
        factory: factory,
        habitId: UUID(),
        onSave: {}
    )
}

#Preview("Authorized") {
    HabitAppPickerSheetPreview()
}

/// Preview helper for authorized state.
private struct HabitAppPickerSheetPreview: View {
    @State private var selection = FamilyActivitySelection()
    @State private var showPicker = false
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        BlockedAppsHeader(habitName: "Morning Run")
                        
                        BlockedAppsSectionHeader(
                            selectedCount: 0,
                            maxApps: 50,
                            onAddRemove: { showPicker = true }
                        )
                        
                        AddAppsPlaceholderCard(onTap: { showPicker = true })
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 120)
                }
                
                VStack(spacing: 0) {
                    Group {
                        if #available(iOS 26.0, *) {
                            Button {
                                // Action
                            } label: {
                                Text("Done")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(.blue)
                            .foregroundStyle(.white)
                        } else {
                            Button {
                                // Action
                            } label: {
                                Text("Done")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(Color.blue)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                    .padding(.top, 60)
                }
                .background(
                    LinearGradient(
                        colors: [
                            DSColors.surfaceElevated.opacity(0),
                            DSColors.surfaceElevated.opacity(0.8),
                            DSColors.surfaceElevated,
                            DSColors.surfaceElevated
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .ignoresSafeArea(.container, edges: .bottom)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {} label: {
                        Image(systemName: "chevron.down").fontWeight(.semibold)
                    }
                    .accessibilityLabel("Close")
                }
            }
            .background(DSColors.surfaceElevated.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .familyActivityPicker(isPresented: $showPicker, selection: $selection)
    }
}
