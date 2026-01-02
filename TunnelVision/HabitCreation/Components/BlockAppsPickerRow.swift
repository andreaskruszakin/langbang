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
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                HStack {
                    Text("Block Apps").font(.system(.title3))
                    Spacer()
                    HStack(spacing: 4) {
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.8)
                                .tint(.gray)
                        } else {
                            Text(statusText)
                                .font(.system(.callout))
                                .foregroundStyle(.gray)
                        }
                        Image(systemName: "chevron.right").foregroundStyle(.gray)
                    }
                }
                .padding(.vertical, 16)
            }
            .padding(.horizontal, 16)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .onTapGesture { onTap() }
            
            // Helper text
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("Selected apps will be blocked during this habit")
                    .font(.footnote)
                    .fontWeight(.medium)
            }
            .foregroundStyle(.gray)
        }
    }
    
    private var statusText: String {
        if selectedAppCount > 0 {
            return "\(selectedAppCount) app\(selectedAppCount == 1 ? "" : "s")"
        }
        return "None"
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
