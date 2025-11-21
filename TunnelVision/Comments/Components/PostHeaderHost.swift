import SwiftUI

/// Wraps VisionPostRow for safe embedding inside the Comments screen
struct PostHeaderHost: View {
    let entry: VisionFeedEntry?
    var onShare: (() -> Void)?
    var onProfileTap: ((VisionFeedEntry.User) -> Void)?

    var body: some View {
        Group {
            if let entry {
                VisionPostRow(
                    entry: entry,
                    onOpenComments: nil,
                    onShare: onShare,
                    onProfileTap: onProfileTap,
                    onBoost: nil,
                    onToggleLike: nil
                )
            } else {
                // Minimal shimmer placeholder
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 220)
            }
        }
        .padding(.top, 8)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            // Placeholder variant
            PostHeaderHost(entry: nil)
                .padding(.horizontal)

            // Real VisionPostRow variant using a sample feed entry
            PostHeaderHost(entry: sampleEntry)
                .padding(.horizontal)
        }
        .padding(.vertical)
    }
    .preferredColorScheme(.dark)
}

// MARK: - Local preview data
private var sampleEntry: VisionFeedEntry {
    let user = VisionFeedEntry.User(
        id: UUID(),
        username: "pukhadavd",
        displayName: "David",
        avatarURL: nil
    )
    let vision = VisionFeedEntry.Vision(
        id: UUID(),
        name: "Founder mode",
        emoji: "👨🏼‍🚀"
    )
    let panels: [HabitPanel] = [
        HabitPanel(
            id: "p1",
            habitId: UUID(),
            habitName: "Content Creation",
            backURL: "https://picsum.photos/400/600",
            frontURL: "https://picsum.photos/200/300",
            createdAt: Date()
        ),
        HabitPanel(
            id: "p2",
            habitId: UUID(),
            habitName: "Gym",
            backURL: "https://picsum.photos/401/600",
            frontURL: nil,
            createdAt: Date()
        )
    ]
    return VisionFeedEntry(
        id: "preview-entry",
        user: user,
        vision: vision,
        visionGroupId: UUID(),
        dateKey: VisionFeedMapping.dateKey(from: Date()),
        captureId: UUID(),
        panels: panels,
        hasIncomplete: true,
        boostCount: 0,
        hasBoosted: false,
        lastEventAt: Date().addingTimeInterval(-3600),
        isLiked: false,
        likeCount: 12,
        latestPostId: UUID()
    )
}


