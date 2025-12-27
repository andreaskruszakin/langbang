import SwiftUI
import FamilyControls

/// Sheet for selecting apps to block for a vision using FamilyActivityPicker.
struct VisionAppPickerSheet: View {
    @Binding var selection: FamilyActivitySelection
    let visionName: String
    let visionId: UUID?
    let currentHabitName: String?
    let onSave: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var isAuthorized = false
    @State private var isRequestingAuth = false
    @State private var authError: String?
    @State private var showConfirmationAlert = false
    @State private var linkedHabits: [String] = []
    @State private var isLoadingHabits = false
    
    init(
        selection: Binding<FamilyActivitySelection>,
        visionName: String,
        visionId: UUID? = nil,
        currentHabitName: String? = nil,
        onSave: @escaping () -> Void
    ) {
        self._selection = selection
        self.visionName = visionName
        self.visionId = visionId
        self.currentHabitName = currentHabitName
        self.onSave = onSave
    }
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Block Apps")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .task { await checkAuthorization() }
        .alert("Edit App Blocking", isPresented: $showConfirmationAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Got it, Continue") {
                onSave()
                dismiss()
            }
        } message: {
            Text(confirmationMessage)
        }
    }
    
    // MARK: - Content
    
    @ViewBuilder
    private var content: some View {
        if isRequestingAuth {
            ProgressView("Requesting permission...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = authError {
            errorView(error)
        } else if isAuthorized {
            pickerContent
        } else {
            authorizationRequiredView
        }
    }
    
    private var pickerContent: some View {
        // Family Activity Picker (full screen)
        FamilyActivityPicker(selection: $selection)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var authorizationRequiredView: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            
            Text("Screen Time Permission Required")
                .font(.headline)
            
            Text("To block distracting apps while you focus, TunnelVision needs access to Screen Time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                Task { await requestAuthorization() }
            } label: {
                Text("Enable Screen Time")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func errorView(_ error: String) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundStyle(.orange)
            
            Text("Permission Denied")
                .font(.headline)
            
            Text(error)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                // Open Settings app
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Open Settings")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.blue)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
                Task { await handleSave() }
            }
            .disabled(!isAuthorized || isLoadingHabits)
        }
    }
    
    // MARK: - Save Handling
    
    private func handleSave() async {
        // If no vision ID, just save directly
        guard let visionId = visionId else {
            onSave()
            dismiss()
            return
        }
        
        isLoadingHabits = true
        
        // Fetch linked habits
        do {
            linkedHabits = try await fetchLinkedHabits(for: visionId)
        } catch {
            #if DEBUG
            print("⚠️ [VisionAppPickerSheet] Failed to fetch linked habits: \(error)")
            #endif
            linkedHabits = []
        }
        
        isLoadingHabits = false
        
        // If there are linked habits, show confirmation
        if !linkedHabits.isEmpty {
            showConfirmationAlert = true
        } else {
            // No linked habits, save directly
                onSave()
                dismiss()
            }
    }
    
    private func fetchLinkedHabits(for visionId: UUID) async throws -> [String] {
        struct HabitRow: Decodable {
            let title: String?
        }
        
        guard let userId = SupabaseManager.shared.currentUser?.id else { return [] }
        
        let response = try await SupabaseManager.shared.client
            .from("habits")
            .select("title")
            .eq("user_id", value: userId.uuidString)
            .eq("vision_group_id", value: visionId.uuidString)
            .execute()
        
        let rows = try JSONDecoder.tv().decode([HabitRow].self, from: response.data)
        return rows.compactMap { $0.title }
    }
    
    private var confirmationMessage: String {
        var lines: [String] = ["Changes will apply to:"]
        
        for habit in linkedHabits {
            if let currentName = currentHabitName, habit == currentName {
                lines.append("• \(habit) (this habit)")
            } else {
                lines.append("• \(habit)")
            }
        }
        
        lines.append("")
        lines.append("All habits in \"\(visionName)\" vision")
        
        return lines.joined(separator: "\n")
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

#Preview {
    VisionAppPickerSheet(
        selection: .constant(FamilyActivitySelection()),
        visionName: "Fitness",
        visionId: UUID(),
        currentHabitName: "Morning Run",
        onSave: {}
    )
}
