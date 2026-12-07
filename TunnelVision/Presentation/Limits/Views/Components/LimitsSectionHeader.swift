import SwiftUI

struct LimitsSectionHeader: View {
    let title: String
    let subtitle: String?
    let onAdd: () -> Void

    init(title: String, subtitle: String? = nil, onAdd: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.onAdd = onAdd
    }

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DSTypography.title3)
                    .foregroundStyle(DSColors.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(DSTypography.caption)
                        .foregroundStyle(DSColors.textSecondary)
                }
            }

            Spacer()

            addButton
        }
    }

    @ViewBuilder
    private var addButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
            }
            .accessibilityLabel("Add to \(title)")
            .buttonStyle(.glass)
            .clipShape(Circle())
        } else {
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay { Circle().stroke(Color.white.opacity(0.18)) }
            }
            .accessibilityLabel("Add to \(title)")
            .buttonStyle(.plain)
        }
    }
}

#Preview("Section Header") {
    VStack(spacing: 20) {
        LimitsSectionHeader(title: "Daily Limits", subtitle: "Set your first daily limit.") {}
        LimitsSectionHeader(title: "Focus Schedules") {}
    }
    .padding()
    .appBackground()
    .preferredColorScheme(.dark)
}
