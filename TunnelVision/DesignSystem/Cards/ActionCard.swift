import SwiftUI

/// A standardized card with leading icon/emoji, title, subtitle, and an optional trailing action button.
/// Replaces feature-specific cards like HabitSetupCard.
public struct ActionCard: View {
    public let icon: String
    public let isEmoji: Bool
    public let title: String
    public let subtitle: String
    public let actionTitle: String?
    public let actionIcon: String?
    public let action: (() -> Void)?
    
    public init(
        emoji: String,
        title: String,
        subtitle: String,
        actionTitle: String? = nil,
        actionIcon: String? = "plus",
        action: (() -> Void)? = nil
    ) {
        self.icon = emoji
        self.isEmoji = true
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
    }
    
    public init(
        systemImage: String,
        title: String,
        subtitle: String,
        actionTitle: String? = nil,
        actionIcon: String? = "plus",
        action: (() -> Void)? = nil
    ) {
        self.icon = systemImage
        self.isEmoji = false
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
    }
    
    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                if isEmoji {
                    Text(icon)
                        .font(.largeTitle)
                } else {
                    Image(systemName: icon)
                        .font(.largeTitle)
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.footnote)
                        .fontWeight(.medium)
                        .foregroundStyle(.gray)
                }
            }

            Spacer(minLength: 12)

            if let action = action {
                actionButton(action: action)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .fill(Color.white.opacity(0.03))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .stroke(.quaternary, lineWidth: 1)
        }
    }
    
    @ViewBuilder
    private func actionButton(action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 6) {
                    if let actionIcon {
                        Image(systemName: actionIcon)
                    }
                    if let actionTitle {
                        Text(actionTitle)
                    }
                }
                .font(.footnote)
                .fontWeight(.semibold)
            }
            .buttonStyle(.glass)
        } else {
            Button(action: action) {
                HStack(spacing: 6) {
                    if let actionIcon {
                        Image(systemName: actionIcon)
                    }
                    if let actionTitle {
                        Text(actionTitle)
                    }
                }
                .font(.footnote)
                .fontWeight(.semibold)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().stroke(Color.white.opacity(0.18)) }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Previews

#Preview("Action Card Variants") {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            ActionCard(
                emoji: "💻",
                title: "Work Time",
                subtitle: "Weekdays, 09:00 – 17:00",
                actionTitle: "Add",
                action: {}
            )
            
            ActionCard(
                systemImage: "bolt.fill",
                title: "Premium Features",
                subtitle: "Unlock everything",
                actionTitle: "Upgrade",
                action: {}
            )
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
