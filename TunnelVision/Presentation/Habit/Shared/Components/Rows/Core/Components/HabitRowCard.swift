import SwiftUI

struct HabitRowCard<Title: View, Subtitle: View, Trailing: View, BackgroundOverlay: View>: View {
    let emoji: String
    let title: Title
    let subtitle: Subtitle
    let trailing: Trailing
    let backgroundOverlay: BackgroundOverlay
    let showsTrailing: Bool
    let cardStyle: HabitRowCardStyle
    let emojiOpacity: Double
    let accentColor: Color?

    init(
        emoji: String,
        showsTrailing: Bool = true,
        cardStyle: HabitRowCardStyle = .glassInteractive,
        emojiOpacity: Double = 1.0,
        accentColor: Color? = nil,
        @ViewBuilder title: () -> Title,
        @ViewBuilder subtitle: () -> Subtitle,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder backgroundOverlay: () -> BackgroundOverlay = { EmptyView() }
    ) {
        self.emoji = emoji
        self.title = title()
        self.subtitle = subtitle()
        self.trailing = trailing()
        self.backgroundOverlay = backgroundOverlay()
        self.showsTrailing = showsTrailing
        self.cardStyle = cardStyle
        self.emojiOpacity = emojiOpacity
        self.accentColor = accentColor
    }

    init(
        emoji: String,
        cardStyle: HabitRowCardStyle = .glassInteractive,
        emojiOpacity: Double = 1.0,
        accentColor: Color? = nil,
        @ViewBuilder title: () -> Title,
        @ViewBuilder subtitle: () -> Subtitle,
        @ViewBuilder backgroundOverlay: () -> BackgroundOverlay = { EmptyView() }
    ) where Trailing == EmptyView {
        self.init(
            emoji: emoji,
            showsTrailing: false,
            cardStyle: cardStyle,
            emojiOpacity: emojiOpacity,
            accentColor: accentColor,
            title: title,
            subtitle: subtitle,
            trailing: { EmptyView() },
            backgroundOverlay: backgroundOverlay
        )
    }

    var body: some View {
        let hasSubtitle = Subtitle.self != EmptyView.self
        let content = HStack(alignment: .center, spacing: 16) {
            HabitRowLeadingIcon(emoji: emoji, opacity: emojiOpacity)
            VStack(alignment: .leading, spacing: hasSubtitle ? 4 : 0) {
                if hasSubtitle {
                    title
                    subtitle
                } else {
                    Spacer(minLength: 0)
                    title
                    Spacer(minLength: 0)
                }
            }
            .frame(minHeight: hasSubtitle ? 0 : HabitRowTitle.lineHeight + HabitRowSubtitle.lineHeight + 4)
            Spacer(minLength: 0)
            if showsTrailing {
                trailing
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(
            ZStack {
                if let accentColor {
                    HabitRowVisionGlow(
                        color: accentColor,
                        intensity: cardStyle == .outline ? 1.6 : 1.0
                    )
                }
                backgroundOverlay
            }
        )
        .contentShape(.rect(cornerRadius: HabitRowTokens.cornerRadius))

        switch cardStyle {
        case .glass:
            if #available(iOS 26.0, *) {
                content.glassCard(cornerRadius: HabitRowTokens.cornerRadius)
            } else {
                fallbackCard(content)
            }
        case .glassInteractive:
            if #available(iOS 26.0, *) {
                content.glassCard(cornerRadius: HabitRowTokens.cornerRadius, style: .interactive)
            } else {
                fallbackCard(content)
            }
        case .outline:
            content
                .overlay(
                    RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                )
        }
    }

    private func fallbackCard<Content: View>(_ content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                RowTokens.backgroundLight.opacity(0.96),
                                RowTokens.backgroundLight.opacity(0.82)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
    }
}
