import SwiftUI

struct CommentCell: View {
    let model: SupabaseManager.CommentModel
    let isMine: Bool
    var onDelete: (UUID) -> Void = { _ in }
    var onReply: (() -> Void)? = nil
    var onProfileTap: ((UUID) -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AvatarView(
                userId: model.user_id.uuidString,
                fallbackURL: model.profileImageUrl,
                size: .sm,
                border: .none,
                accessibilityLabel: model.username ?? model.displayName
            )
            .onTapGesture { onProfileTap?(model.user_id) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top, spacing: 4) {
                    Text(model.username ?? model.displayName ?? "")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(.white)
                    if let t = model.created_at {
                        Text(relativeAgo(t))
                            .font(.footnote)
                            .foregroundStyle(.gray)
                    }
                }
                Text(model.comment_text)
                    .font(.system(.body))
                    .foregroundStyle(.white)
                Button(action: { onReply?() }) {
                    Text("Reply")
                        .font(.system(.footnote))
                        .foregroundStyle(.gray)
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .onTapGesture { onProfileTap?(model.user_id) }
            Spacer()
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if isMine, let id = model.id {
                Button(role: .destructive) { onDelete(id) } label: { Label("Delete", systemImage: "trash") }
            }
        }
    }

    // avatar removed in favor of AvatarView

    private func relativeAgo(_ date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 5 { return "now" }
        let m = seconds / 60
        if m < 60 { return "\(m)m ago" }
        let h = m / 60
        if h < 24 { return "\(h)h ago" }
        let d = h / 24
        return "\(d)d ago"
    }
}

#Preview {
    var m = SupabaseManager.CommentModel(id: UUID(), post_id: UUID(), user_id: UUID(), comment_text: "Nice shot!", created_at: Date().addingTimeInterval(-50*60))
    m.username = "marcomargittati"
    return ZStack {
        Color.black.ignoresSafeArea()
        CommentCell(model: m, isMine: true, onProfileTap: { _ in })
    }
    .preferredColorScheme(.dark)
}


