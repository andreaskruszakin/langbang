import SwiftUI
#if canImport(RiveRuntime)
import RiveRuntime
#endif

struct LeaderboardRowView: View {
    let entry: LeaderboardEntry
    let metric: LeaderboardMetric
    var isCurrentUser: Bool = false
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    private var valueText: String {
        switch metric {
        case .streaks: return "\(entry.streaks)"
        case .habitsDone: return "\(entry.habitsDone)"
        case .proofsTaken: return "\(entry.proofsTaken)"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            RankBadgeView(rank: entry.rank)
            avatar
            Text(isCurrentUser ? "me" : entry.username)
                .fontWeight(.medium)
                .foregroundStyle(.primary)
            Spacer()
            HStack(spacing: 6) {
                if metric == .streaks {
                    FlameIconView()
                        .frame(width: 16, height: 16)
                        .accessibilityHidden(true)
                }
                Text(valueText)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.yellow)
            }
        }
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .onTapGesture {
            profileRouter.presentProfile(
                userId: entry.id,
                prefill: PublicProfilePrefill(
                    username: entry.username,
                    displayName: entry.username,
                    avatarURL: entry.avatarURL?.absoluteString
                )
            )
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
            border: .double()
        )
            .frame(width: 30, height: 30)
    }
}

#if canImport(RiveRuntime)
/// Displays a paused Rive flame if RiveRuntime is available; used for streaks.
private struct FlameIconView: View {
    private let rive = RiveViewModel(fileName: "flame_animationff")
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

#Preview {
    LeaderboardRowView(
        entry: .init(username: "Me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120, proofsTaken: 58, rank: 1),
        metric: .streaks
    )
    .environmentObject(ProfileRoutingManager())
    .preferredColorScheme(.dark)
}
