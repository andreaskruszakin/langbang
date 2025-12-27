import SwiftUI

/// Row for selecting apps to block during this habit.
/// Links to VisionPickerSheet since app blocking is configured per-vision.
struct BlockAppsPickerRow: View {
    var onTap: () -> Void
    var visionName: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                HStack {
                    Text("Block Apps").font(.system(.title3))
                    Spacer()
                    HStack(spacing: 4) {
                        Text(statusText)
                            .font(.system(.callout))
                            .foregroundStyle(.gray)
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
                Text("Only these apps will be blocked during sessions")
                    .font(.footnote)
                    .fontWeight(.medium)
            }
            .foregroundStyle(.gray)
        }
    }
    
    private var statusText: String {
        if let vision = visionName, !vision.isEmpty {
            return "Via \(vision)"
        }
        return "None"
    }
}

#Preview {
    VStack(spacing: 16) {
        BlockAppsPickerRow(onTap: {}, visionName: nil)
        BlockAppsPickerRow(onTap: {}, visionName: "Fitness")
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}

