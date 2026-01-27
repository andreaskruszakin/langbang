import SwiftUI

/// Row for selecting apps to block during this habit.
/// Now links directly to habit-level app picker (not vision).
struct BlockAppsPickerRow: View {
    var onTap: () -> Void
    var selectedAppCount: Int
    var isLoading: Bool
    
    init(onTap: @escaping () -> Void, selectedAppCount: Int = 0, isLoading: Bool = false) {
        self.onTap = onTap
        self.selectedAppCount = selectedAppCount
        self.isLoading = isLoading
    }
    
    var body: some View {
        PickerRow(
            title: "Block Apps",
            value: statusText,
            helperText: "Selected apps will be blocked during this habit",
            helperIcon: "hand.raised.fill",
            isLoading: isLoading,
            action: onTap
        )
    }
    
    private var statusText: String? {
        if selectedAppCount > 0 {
            return "\(selectedAppCount) app\(selectedAppCount == 1 ? "" : "s")"
        }
        return nil
    }
}

#Preview {
    VStack(spacing: 16) {
        BlockAppsPickerRow(onTap: {}, selectedAppCount: 0)
        BlockAppsPickerRow(onTap: {}, selectedAppCount: 1)
        BlockAppsPickerRow(onTap: {}, selectedAppCount: 5)
        BlockAppsPickerRow(onTap: {}, selectedAppCount: 0, isLoading: true)
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
