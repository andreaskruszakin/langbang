import SwiftUI

struct VisionPostRow: View {
    let entry: VisionFeedEntry
    var onOpenComments: (() -> Void)?
    var onShare: (() -> Void)?
    var onProfileTap: ((VisionFeedEntry.User) -> Void)?
    var onBoost: (() -> Void)?
    var onToggleLike: ((VisionFeedEntry) -> Void)?
    var onDeletePanel: ((HabitPanel) -> Void)?
    
    private var isOwner: Bool {
        entry.user.id == SupabaseManager.shared.currentUser?.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(alignment: .top, spacing: 8) {
                AvatarView(
                    userId: entry.user.id.uuidString,
                    fallbackURL: entry.user.avatarURL,
                    size: .m,
                    border: .none,
                    accessibilityLabel: entry.user.username,
                    useCachedLoader: true
                )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(entry.user.username)
                            .font(.system(.headline, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(timeAgo(from: entry.lastEventAt))
                            .font(.system(.body))
                            .foregroundStyle(.gray)
                    }
                    Text("\(entry.vision.name) \(entry.vision.emoji ?? "")")
                        .font(.system(.body))
                        .foregroundStyle(.white)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .background(Color.black.opacity(0.001))
            .contentShape(Rectangle())
            .onTapGesture { onProfileTap?(entry.user) }

            // Horizontal panels
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(entry.panels) { panel in
                        let backURL = SupabaseImageURL.transformed(panel.backURL, width: 380)
                        let frontURL = panel.frontURL.map { SupabaseImageURL.transformed($0, width: 190) }
                        HabitPhotoStack(
                            backURL: backURL,
                            frontURL: frontURL,
                            habitName: panel.habitName,
                            isOwner: isOwner,
                            onDelete: { onDeletePanel?(panel) }
                        )
                    }
                    // NOTE: We intentionally show the Boost panel for any friend
                    // entry (user != viewer), even if we couldn't infer an
                    // "incomplete" status for their habits. Relying solely on
                    // `hasIncomplete` requires visibility into friends'
                    // v_habits_in_progress rows (which can be limited by RLS),
                    // causing the Boost CTA to disappear even when friends
                    // actually have habits today. Treating all friend entries as
                    // boostable guarantees that boosts from accepted friends are
                    // always surfaced in the feed.
                    if entry.user.id != SupabaseManager.shared.currentUser?.id {
                        BoostPanel(isBoosted: entry.hasBoosted) { onBoost?() }
                            .frame(width: 190, height: 250)
                    }
                }
                .padding(.trailing, 16)
                .padding(.leading, 72)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Action bar
            HStack(alignment: .center, spacing: 24) {
                Button {
                    onToggleLike?(entry)
                } label: {
                    Image(systemName: entry.isLiked ? "heart.fill" : "heart")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(entry.isLiked ? .red : .gray)
                        .frame(width: 18, height: 18)
                        .contentTransition(.symbolEffect(.replace.downUp.wholeSymbol, options: .nonRepeating))
                        .accessibilityLabel("Like")
                }

                Button(action: { onOpenComments?() }) {
                    Image(systemName: "bubble.right")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.gray)
                        .frame(width: 18, height: 18)
                        .padding(.vertical, 1)
                        .accessibilityLabel("Comments")
                }

                Button(action: { onShare?() }) {
                    Image(systemName: "paperplane")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.gray)
                        .frame(width: 18, height: 18)
                        .rotationEffect(.degrees(45))
                        .accessibilityLabel("Share")
                }
            }
            .padding(.leading, 72)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .clipped()
        }
    }

    private func timeAgo(from date: Date) -> String {
        let now = Date()
        let comps = Calendar.current.dateComponents([.month, .weekOfYear, .day, .hour, .minute], from: date, to: now)
        if let m = comps.month, m >= 1 { return "\(m)m" }
        if let w = comps.weekOfYear, w >= 1 { return "\(w)w" }
        if let d = comps.day, d >= 1 { return "\(d)d" }
        if let h = comps.hour, h >= 1 { return "\(h)h" }
        if let min = comps.minute, min >= 1 { return "\(min)m" }
        return "now"
    }
}


#Preview("VisionPostRow") {
    let entry = VisionFeedEntry(
        id: "sample",
        user: .init(id: UUID(), username: "pukhadavd", displayName: "David", avatarURL: nil),
        vision: .init(id: UUID(), name: "Founder mode", emoji: "👨🏼‍🚀"),
        visionGroupId: UUID(),
        dateKey: "2025-10-15",
        captureId: UUID(),
        panels: [
            HabitPanel(id: "h1", habitId: UUID(), habitName: "Content Creation", backURL: "https://picsum.photos/400/600", frontURL: "https://picsum.photos/200/300", createdAt: Date()),
            HabitPanel(id: "h2", habitId: UUID(), habitName: "Gym", backURL: "https://picsum.photos/401/600", frontURL: nil, createdAt: Date())
        ],
        hasIncomplete: true,
        boostCount: 2,
        hasBoosted: false,
        lastEventAt: Date().addingTimeInterval(-3600),
        isLiked: false,
        likeCount: 0,
        latestPostId: nil
    )
    VisionPostRow(entry: entry)
        .background(Color.black)
}
