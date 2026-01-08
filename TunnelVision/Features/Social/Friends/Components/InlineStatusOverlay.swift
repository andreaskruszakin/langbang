import SwiftUI

/// Compact inline status overlay for empty/error states.
/// Shows an icon and a message inside a small rounded card.
struct InlineStatusOverlay: View {
    let icon: String
    let message: String
    var tint: Color = Color(red: 1, green: 0.25, blue: 0.45)
    var gradient: [Color]? = nil
    var cornerRadius: CGFloat = 16

    private var backgroundGradient: LinearGradient {
        let colors = gradient ?? [
            Color(red: 0.35, green: 0, blue: 0.05).opacity(0.9),
            Color(red: 0.15, green: 0, blue: 0.05).opacity(0.9)
        ]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(tint)
            Text(message)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(backgroundGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(tint.opacity(0.25), lineWidth: 1)
                )
        )
        .fixedSize()
    }
}

// No symbol animation here to avoid visibility issues on some OS/configs.

#Preview("InlineStatusOverlay") {
    ZStack {
        Color.black.ignoresSafeArea()
        InlineStatusOverlay(icon: "person.crop.circle.badge.xmark", message: "No user found to add")
    }
    .preferredColorScheme(.dark)
}
