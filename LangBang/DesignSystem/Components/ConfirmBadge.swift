import SwiftUI

/// The confirmation that pops in when a word is saved or caught: a check and a short line on glass.
struct ConfirmBadge: View {
    var title: String
    var icon: String = "checkmark.circle.fill"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LBColor.accentText)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(LBColor.text)
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .glassEffect(cornerRadius: 26, tint: .black.opacity(0.35))
        .accessibilityElement(children: .combine)
    }
}
