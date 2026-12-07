import SwiftUI
#if canImport(RiveRuntime)
import RiveRuntime
#endif

struct LeaderboardRowView: View {
    let entry: LeaderboardEntry
    let metric: LeaderboardMetric
    var isCurrentUser: Bool = false
    var isLocked: Bool = false
    var verticalPadding: CGFloat = 16
    @Environment(ProfileRoutingManager.self) private var profileRouter

    /// Current metric value for this entry
    private var metricValue: Int {
        switch metric {
        case .streaks: return entry.streaks
        case .habitsDone: return entry.habitsDone
        }
    }
    
    /// Whether the user is "inactive" (has 0 for current metric)
    private var isInactive: Bool {
        metricValue == 0
    }
    
    /// Gradient for habits done metric (blue → cyan, left to right)
    private var habitsDoneGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.59, green: 0.82, blue: 1.0),
                Color(red: 0.51, green: 0.96, blue: 1.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    var body: some View {
        HStack(spacing: 12) {
            // Rank badge - blur only when inactive (don't blur for locked state)
            RankBadgeView(rank: entry.rank)
                .blur(radius: isInactive ? 4 : 0)
            
            // Avatar - blur when inactive or locked
            avatar
                .blur(radius: (isInactive || isLocked) ? 4 : 0)
            
            HStack(spacing: 6) {
                Text(isCurrentUser ? "me" : entry.username)
                    .fontWeight(.medium)
                    .foregroundStyle((isInactive || isLocked) ? .secondary : .primary)
                    .blur(radius: isLocked ? 4 : 0)
                
                if entry.isPremium && !isLocked {
                    UserProBadge()
                }
            }
            
            Spacer()
            
            // Value indicator
            if isInactive && !isLocked {
                Image(systemName: "zzz")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 6) {
                    switch metric {
                    case .streaks:
                        FlameIconView()
                            .frame(width: 16, height: 16)
                            .accessibilityHidden(true)
                        Text("\(metricValue)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 1.0, green: 0.74, blue: 0.2),
                                        Color(red: 1.0, green: 0.91, blue: 0.44)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    case .habitsDone:
                        Image(systemName: "sparkle")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(habitsDoneGradient)
                            .accessibilityHidden(true)
                        Text("\(metricValue)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(habitsDoneGradient)
                    }
                }
            }
        }
        .padding(.vertical, verticalPadding)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isLocked {
                profileRouter.presentProfile(
                    userId: entry.id,
                    prefill: PublicProfilePrefill(
                        username: entry.username,
                        displayName: entry.username,
                        avatarURL: entry.avatarURL?.absoluteString
                    )
                )
            }
        }
        .background {
            if isCurrentUser {
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color.white.opacity(0), location: 0.0),
                        .init(color: Color.white.opacity(0.06), location: 0.5), // brightest at center
                        .init(color: Color.white.opacity(0), location: 1.0)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
    }

    private var avatar: some View {
        AvatarView(
            userId: entry.id.uuidString,
            fallbackURL: entry.avatarURL?.absoluteString,
            size: .s,
            border: .double(),
            name: entry.username
        )
            .frame(width: 30, height: 30)
    }
}

#if canImport(RiveRuntime)
/// Displays a paused Rive flame if RiveRuntime is available; used for streaks.
private struct FlameIconView: View {
    @StateObject private var rive = RiveViewModel(fileName: "flame_animationff")
    var body: some View {
        rive.view()
            .onAppear { rive.stop() } // keep first frame (no animation)
    }
}
#else
/// Safe fallback if RiveRuntime isn't available or asset is missing.
private struct FlameIconView: View {
    var body: some View {
        Image(systemName: "flame.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.yellow)
    }
}
#endif

#Preview("Streaks") {
    LeaderboardRowView(
        entry: .init(username: "Me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120, rank: 1),
        metric: .streaks
    )
    .environment(ProfileRoutingManager())
    .preferredColorScheme(.dark)
}

#Preview("Habits Done") {
    LeaderboardRowView(
        entry: .init(username: "Me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120, rank: 1),
        metric: .habitsDone
    )
    .environment(ProfileRoutingManager())
    .preferredColorScheme(.dark)
}

#Preview("Inactive User (0 streak)") {
    VStack(spacing: 0) {
        LeaderboardRowView(
            entry: .init(username: "ActiveUser", avatarURL: URL(string: "https://picsum.photos/seed/active/200"), streaks: 5, habitsDone: 10, rank: 1),
            metric: .streaks
        )
        LeaderboardRowView(
            entry: .init(username: "InactiveUser", avatarURL: URL(string: "https://picsum.photos/seed/inactive/200"), streaks: 0, habitsDone: 0, rank: 2),
            metric: .streaks
        )
        LeaderboardRowView(
            entry: .init(username: "AnotherInactive", avatarURL: nil, streaks: 0, habitsDone: 5, rank: 3),
            metric: .streaks
        )
    }
    .padding()
    .environment(ProfileRoutingManager())
    .preferredColorScheme(.dark)
}
