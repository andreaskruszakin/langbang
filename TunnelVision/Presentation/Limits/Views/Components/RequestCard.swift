import SwiftUI

// MARK: - Request Card

struct RequestCard: View {
    let request: UnlockRequest
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                requestAvatar

                VStack(alignment: .leading, spacing: 2) {
                    Text(request.senderName)
                        .font(DSTypography.headline)
                        .foregroundStyle(DSColors.textPrimary)

                    Text(request.senderUsername)
                        .font(DSTypography.caption)
                        .foregroundStyle(DSColors.textSecondary)

                    Text(pleaText)
                        .font(DSTypography.caption)
                        .foregroundStyle(DSColors.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(relativeTime)
                        .font(DSTypography.small)
                        .foregroundStyle(DSColors.textSecondary)

                    Image(systemName: "chevron.right")
                        .font(.system(size: RowTokens.accessoryIconSize, weight: .semibold))
                        .foregroundStyle(DSColors.textSecondary)
                }
            }
            .padding(CardTokens.padding)
            .glassCard(style: .interactive)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(request.senderName), \(pleaText)")
    }

    // MARK: - Subviews

    private var requestAvatar: some View {
        ZStack {
            Circle()
                .fill(Color.blue)
                .frame(width: 44, height: 44)

            Image(systemName: "hourglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Computed

    private var pleaText: String {
        if request.timeRequested > 0 {
            return "Begging for \(request.timeRequested) minutes"
        }
        return request.plea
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
    VStack(spacing: 16) {
        RequestCard(
            request: LimitsViewModel.preview().incomingRequests[0],
            onTap: {}
        )

        RequestsEmptyCard(message: "No Outgoing Time Requests")
    }
    .padding()
    .appBackground()
    .preferredColorScheme(.dark)
}
