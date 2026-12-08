import SwiftUI

/// The confirmation that pops in when a word is saved or caught: an icon and a short line on glass.
struct ConfirmBadge: View {
    var title: String
    var icon: LBIcon = .saved

    var body: some View {
        HStack(spacing: 8) {
            icon.image(22)
                .foregroundStyle(LBColor.text)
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
