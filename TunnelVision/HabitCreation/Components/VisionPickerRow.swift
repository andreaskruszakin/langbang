import SwiftUI

struct VisionPickerRow: View {
    var onTap: () -> Void
    var value: String?
    var emoji: String?
    // Optional custom helper copy; when nil, uses VisionHelperText default
    var helperText: String? = nil
    // Control whether the helper shows the SF Symbol icon (default true to preserve existing behavior)
    var showHelperIcon: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                HStack {
                    Text("Vision").font(.system(.title3))
                    Spacer()
                    HStack(spacing: 4) {
                        if let value, !value.isEmpty {
                            if let emoji, !emoji.isEmpty {
                                Text(emoji)
                            }
                            Text(value)
                                .font(.system(.callout))
                                .foregroundStyle(.gray)
                        } else {
                            Text("None")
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
            if let helperText {
                VisionHelperText(text: helperText, showIcon: showHelperIcon)
            } else {
                VisionHelperText(showIcon: showHelperIcon)
            }
        }
    }
}

/// Reusable helper text explaining what a Vision is
struct VisionHelperText: View {
    var text: String = "Vision: the goal behind this habit."
    var showIcon: Bool = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if showIcon {
                Image(systemName: "mountain.2")
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(text)
                .font(.footnote)
                .fontWeight(.medium)
        }
        .foregroundStyle(.gray)
    }
}
