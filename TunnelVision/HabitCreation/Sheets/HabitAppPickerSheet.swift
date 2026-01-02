import SwiftUI
import FamilyControls

/// Sheet for selecting apps to block for a specific habit.
/// Shows a list of selected apps with option to add/remove via FamilyActivityPicker.
struct HabitAppPickerSheet: View {
    @Binding var selection: FamilyActivitySelection
    let habitName: String
    let habitId: UUID?
    let onSave: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var isAuthorized = false
    @State private var isRequestingAuth = false
    @State private var authError: String?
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
        habitId: UUID? = nil,
        onSave: @escaping () -> Void
    ) {
        self._selection = selection
        self.habitName = habitName
        self.habitId = habitId
        self.onSave = onSave
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .tint(.white)
        .task { await checkAuthorization() }
        .familyActivityPicker(isPresented: $showSystemPicker, selection: $selection)
    }
    
    // MARK: - Content
    
    @ViewBuilder
    private var content: some View {
        if isRequestingAuth {
            ProgressView("Requesting permission...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = authError {
            ScreenTimeAuthDeniedView(errorMessage: error)
        } else if isAuthorized {
            authorizedContent
        } else {
            ScreenTimeAuthRequiredView(onRequestAuth: {
                Task { await requestAuthorization() }
            })
        }
    }
    
    private var authorizedContent: some View {
        ZStack(alignment: .bottom) {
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
                .padding(.bottom, 160) // Extra padding for floating button
                .animation(.easeInOut(duration: 0.25), value: selectionIdentifier)
            }
            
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
            Group {
                if #available(iOS 26.0, *) {
                    Button {
                        onSave()
                        dismiss()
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
                        onSave()
                        dismiss()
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
            .padding(.bottom, 32) // Extra bottom padding for floating feel
            .padding(.top, 60)    // Increased top padding to show more gradient
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.1098, green: 0.1098, blue: 0.1192).opacity(0),
                    Color(red: 0.1098, green: 0.1098, blue: 0.1192).opacity(0.8),
                    Color(red: 0.1098, green: 0.1098, blue: 0.1192),
                    Color(red: 0.1098, green: 0.1098, blue: 0.1192)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .ignoresSafeArea(.container, edges: .bottom)
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .fontWeight(.semibold)
            }
        }
    }
    
    // MARK: - Authorization
    
    private func checkAuthorization() async {
        let status = AuthorizationCenter.shared.authorizationStatus
        isAuthorized = status == .approved
    }
    
    private func requestAuthorization() async {
        isRequestingAuth = true
        authError = nil
        
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
            if !isAuthorized {
                authError = "Screen Time access was denied. Please enable it in Settings > Screen Time."
            }
        } catch {
            authError = error.localizedDescription
        }
        
        isRequestingAuth = false
    }
}

// MARK: - Previews

#Preview("Default") {
    HabitAppPickerSheet(
        selection: .constant(FamilyActivitySelection()),
        habitName: "Morning Run",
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
                            Color(red: 0.1098, green: 0.1098, blue: 0.1192).opacity(0),
                            Color(red: 0.1098, green: 0.1098, blue: 0.1192).opacity(0.8),
                            Color(red: 0.1098, green: 0.1098, blue: 0.1192),
                            Color(red: 0.1098, green: 0.1098, blue: 0.1192)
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
                }
            }
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .familyActivityPicker(isPresented: $showPicker, selection: $selection)
    }
}

