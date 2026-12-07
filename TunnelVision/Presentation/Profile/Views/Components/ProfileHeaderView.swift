import SwiftUI

struct ProfileHeaderView: View {
    let userId: String
    let displayName: String
    let username: String
    let avatarURL: String?
    var isNameLoaded: Bool = true
    /// Bucketed percentile rank (1, 5, 10, 25, 50) or nil for placeholder
    var percentileRank: Int? = nil
    /// Whether this user has premium subscription
    var isPremium: Bool = false
    
    private var rankDisplayText: String {
        if let rank = percentileRank {
            return "\(rank)%"
        }
        return "--%"
    }
    
    private var rankColor: Color {
        guard let rank = percentileRank else {
            return Color.gray.opacity(0.5)
        }
        // Gold tint for top performers
        switch rank {
        case 1:
            return DSColors.streakGold     // Bright gold for Top 1%
        case 5:
            return Color(red: 0.9192, green: 0.6894, blue: 0.1814) // Gold
        case 10:
            return Color(red: 0.85, green: 0.65, blue: 0.13)   // Darker gold
        case 25:
            return Color(red: 0.75, green: 0.55, blue: 0.15)   // Bronze-gold
        default:
            return Color(red: 0.6, green: 0.5, blue: 0.2)      // Muted gold for Top 50%
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            AvatarView(userId: userId, fallbackURL: avatarURL, size: .l, border: .double(), accessibilityLabel: "profile-header", name: displayName.isEmpty ? username : displayName)

            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if isNameLoaded {
                        HStack(spacing: 6) {
                        Text(displayName.isEmpty ? username : displayName)
                            .font(.system(.title2, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .layoutPriority(1)
                            
                            if isPremium {
                                UserProBadge()
                            }
                        }
                            .transition(.blurFadeCombined)
                    }
                }
                .animation(.easeInOut(duration: 0.24), value: isNameLoaded)

                HStack(spacing: 6) {
                    HStack(spacing: 2) {
                        Image(systemName: "laurel.leading")
                            .font(.system(size: 10))
                            .foregroundStyle(rankColor)
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(rankColor)
                        Image(systemName: "laurel.trailing")
                            .font(.system(size: 10))
                            .foregroundStyle(rankColor)
                    }
                    HStack(spacing: 2) {
                        Text("Top")
                            .font(.system(.caption, weight: .semibold))
                            .foregroundStyle(rankColor)
                        Text(rankDisplayText)
                            .font(.system(.caption, weight: .semibold))
                            .foregroundStyle(rankColor)
                            .contentTransition(.numericText())
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(percentileRank != nil ? rankColor.opacity(0.5) : Color.gray.opacity(0.25))
                }
                .animation(.easeInOut(duration: 0.3), value: percentileRank)
            }
        }
    }
}

#Preview("Top 1% + Premium") {
    ZStack { AppBackground()
        ProfileHeaderView(userId: UUID().uuidString, displayName: "Pukha", username: "pukhadavid", avatarURL: nil, isNameLoaded: true, percentileRank: 1, isPremium: true)
            .padding()
    }.preferredColorScheme(.dark)
}

#Preview("Top 10%") {
    ZStack { AppBackground()
        ProfileHeaderView(userId: UUID().uuidString, displayName: "Pukha", username: "pukhadavid", avatarURL: nil, isNameLoaded: true, percentileRank: 10)
            .padding()
    }.preferredColorScheme(.dark)
}

#Preview("Premium (Free Tier)") {
    ZStack { AppBackground()
        ProfileHeaderView(userId: UUID().uuidString, displayName: "Pukha", username: "pukhadavid", avatarURL: nil, isNameLoaded: true, percentileRank: nil, isPremium: true)
            .padding()
    }.preferredColorScheme(.dark)
}

private extension AnyTransition {
    static var blurFadeCombined: AnyTransition {
        .modifier(
            active: BlurFadeModifier(opacity: 0, radius: 6, scale: 0.94),
            identity: BlurFadeModifier(opacity: 1, radius: 0, scale: 1)
        )
    }
}

private struct BlurFadeModifier: ViewModifier {
    let opacity: Double
    let radius: CGFloat
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale, anchor: .leading)
            .blur(radius: radius)
    }
}
