import SwiftUI

struct ActivityRow: View {
    let item: ActivityViewModel.ActivityItem
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                avatars
                Spacer()
                Text(relativeTime)
                    .font(.footnote)
                    .foregroundStyle(Color(red: 0.38823, green: 0.38824, blue: 0.40113))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            primaryText
                .font(.subheadline.weight(.regular))
                .foregroundStyle(.white)
                .contentShape(Rectangle())
                .onTapGesture {
                    if let actor = primaryActor {
                        profileRouter.presentProfile(
                            userIdString: actor.id,
                            prefill: PublicProfilePrefill(
                                username: actor.username,
                                displayName: actor.displayName,
                                avatarURL: actor.profileImageUrl
                            )
                        )
                    }
                }
        }
    }

    private var primaryText: Text {
        switch item.kind {
        case .like(let count, let actors):
            let headActor = actors.first
            let headUsername = headActor?.username ?? headActor?.displayName ?? "Someone"
            let others = max(0, count - 1)
            if others > 0 {
                return Text(headUsername).bold() + Text(" and \(others) others liked your vision.")
            } else {
                return Text(headUsername).bold() + Text(" liked your vision.")
            }

        case .comment(let actor, let text):
            let username = actor.username.isEmpty ? actor.displayName : actor.username
            return Text(username).bold() + Text(" commented: \(text)")

        case .boost(let count, let actors):
            let headActor = actors.first
            let headUsername = headActor?.username ?? headActor?.displayName ?? "Someone"
            let others = max(0, count - 1)
            if others > 0 {
                return Text(headUsername).bold() + Text(" and \(others) others boosted your vision.")
            } else {
                return Text(headUsername).bold() + Text(" boosted your vision.")
            }
        }
    }

    private var relativeTime: String {
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .short
        return fmt.localizedString(for: item.createdAt, relativeTo: Date())
    }

    private var avatars: some View {
        HStack(spacing: -16) {
            ForEach(Array(actors.prefix(3)), id: \.id) { actor in
                AvatarView(
                    userId: actor.id,
                    fallbackURL: actor.profileImageUrl,
                    size: .s,
                    border: .single(color: .black, width: 2),
                    accessibilityLabel: actor.displayName
                )
                .contentShape(Circle())
                .onTapGesture {
                    profileRouter.presentProfile(
                        userIdString: actor.id,
                        prefill: PublicProfilePrefill(
                            username: actor.username,
                            displayName: actor.displayName,
                            avatarURL: actor.profileImageUrl
                        )
                    )
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Group {
                switch item.kind {
                case .like:
                    Text("❤️")
                case .boost:
                    Text("⚡️")
                default:
                    EmptyView()
                }
            }
            .offset(x: 4, y: 2) // move left by 2, down by 2
        }
    }

    private var actors: [ActivityViewModel.Actor] {
        switch item.kind {
        case .like(_, let a): return a
        case .comment(let a, _): return [a]
        case .boost(_, let a): return a
        }
    }

    private var primaryActor: ActivityViewModel.Actor? {
        actors.first
    }

    // avatarView replaced by AvatarView
}

#Preview {
    let actor = ActivityViewModel.Actor(id: "1", username: "pukhadavid", displayName: "David", profileImageUrl: nil)
    VStack(spacing: 16) {
        ActivityRow(item: .init(id: "a", createdAt: Date().addingTimeInterval(-3600), kind: .like(count: 6, actors: [actor, actor, actor]), postId: nil, visionId: nil))
        ActivityRow(item: .init(id: "b", createdAt: Date().addingTimeInterval(-86400*2), kind: .comment(actor: actor, text: "oh damnnn!"), postId: nil, visionId: nil))
        ActivityRow(item: .init(id: "c", createdAt: Date().addingTimeInterval(-86400*3), kind: .boost(count: 3, actors: [actor, actor]), postId: nil, visionId: nil))
    }
    .environmentObject(ProfileRoutingManager())
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
