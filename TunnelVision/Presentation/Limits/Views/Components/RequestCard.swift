import SwiftUI
import FamilyControls
import ManagedSettings

// MARK: - Request Card

struct RequestCard: View {
    let request: UnlockRequest
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 12) {
                    Text(headlineText)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(DSColors.textPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    statusBadge
                }

                HStack(spacing: 8) {
                    requestAvatar

                    HStack(spacing: 4) {
                        Text(displayName)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DSColors.textPrimary)

                        Text("•")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DSColors.textTertiary)

                        Text(relativeTime)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DSColors.textSecondary)

                        if applicationToken != nil || categoryToken != nil {
                            Text("•")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DSColors.textTertiary)

                            requestedAppIcon
                        }
                    }

                    Spacer(minLength: 8)
                }
            }
            .padding(CardTokens.padding)
            .glassCard(style: .interactive)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(displayName), \(headlineText)")
    }

    // MARK: - Subviews

    private var requestAvatar: some View {
        Group {
            if let avatarURL = request.senderAvatarURL, !avatarURL.isEmpty {
                AvatarView(
                    url: avatarURL,
                    size: .xs,
                    border: .single(color: Color.white.opacity(0.12)),
                    accessibilityLabel: displayName
                )
            } else {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.16))

                    Text(initials)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DSColors.textPrimary)
                }
                .frame(width: 24, height: 24)
            }
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: badgeSymbol)
                .font(.caption.weight(.semibold))

            Text(badgeTitle)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(badgeForeground)
        .padding(.horizontal, 12)
        .frame(minHeight: 32)
        .background(badgeBackground, in: Capsule())
        .overlay {
            Capsule()
                .stroke(badgeStroke, lineWidth: 1)
        }
    }

    // MARK: - Computed

    private var headlineText: String {
        let trimmed = request.plea.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return "Please let me scroll for \(request.timeRequested) min"
    }

    private var displayName: String {
        let trimmedName = request.senderName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty {
            return trimmedName
        }

        let trimmedUsername = request.senderUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedUsername.isEmpty ? "Unknown" : trimmedUsername
    }

    private var initials: String {
        let parts = displayName.split(separator: " ")
        let firstTwo = parts.prefix(2).compactMap { $0.first }
        let letters = firstTwo.isEmpty ? String(displayName.prefix(2)) : String(firstTwo)
        return letters.uppercased()
    }

    private var relativeTime: String {
        let interval = Date.now.timeIntervalSince(request.date)
        if interval < 60 { return "now" }
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }

    @ViewBuilder
    private var requestedAppIcon: some View {
        if let token = applicationToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else if let token = categoryToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
    }

    private var applicationToken: ApplicationToken? {
        guard let base64 = request.requestedApplicationToken else { return nil }
        return FamilyActivityUtils.decodeAppTokens(from: [base64]).first
    }

    private var categoryToken: ActivityCategoryToken? {
        guard let base64 = request.requestedCategoryToken else { return nil }
        return FamilyActivityUtils.decodeCategoryTokens(from: [base64]).first
    }

    private var badgeTitle: String {
        switch request.status {
        case .pending:
            return "Begging"
        case .approved:
            return "Approved"
        case .denied:
            return "Denied"
        }
    }

    private var badgeSymbol: String {
        switch request.status {
        case .pending:
            return "bubble.left.and.bubble.right.fill"
        case .approved:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        }
    }

    private var badgeBackground: Color {
        switch request.status {
        case .pending:
            return Color.white.opacity(0.08)
        case .approved:
            return Color.green.opacity(0.18)
        case .denied:
            return Color.red.opacity(0.18)
        }
    }

    private var badgeForeground: Color {
        switch request.status {
        case .pending:
            return .white
        case .approved:
            return .green
        case .denied:
            return .red
        }
    }

    private var badgeStroke: Color {
        switch request.status {
        case .pending:
            return Color.white.opacity(0.14)
        case .approved:
            return Color.green.opacity(0.28)
        case .denied:
            return Color.red.opacity(0.28)
        }
    }
}

// MARK: - Empty Card

struct RequestsEmptyCard: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "hourglass.badge.plus")
                .font(.system(size: 32))
                .foregroundStyle(DSColors.textTertiary)

            Text(message)
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .glassCard()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

#Preview("Request Card") {
    let factory = MockAppContainer()
    VStack(spacing: 16) {
        RequestCard(
            request: LimitsViewModel.preview().incomingRequests[0],
            onTap: {}
        )

        RequestsEmptyCard(message: "No Outgoing Time Requests")
    }
    .padding()
    .appBackground()
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}
