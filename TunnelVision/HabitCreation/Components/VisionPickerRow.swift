import SwiftUI

struct VisionPickerRow: View {
    var onTap: () -> Void
    var value: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                HStack {
                    Text("Vision").font(.system(.title3))
                    Spacer()
                    HStack(spacing: 4) {
                        Text(value ?? "None").font(.system(.callout)).foregroundStyle(.gray)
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
            VisionHelperText()
        }
    }
}

/// Reusable helper text explaining what a Vision is
struct VisionHelperText: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "mountain.2")
                .font(.system(size: 12, weight: .semibold))
            Text("Vision: the goal behind this habit.")
                .font(.footnote)
                .fontWeight(.medium)
        }
        .foregroundStyle(.gray)
    }
}
