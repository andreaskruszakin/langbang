import SwiftUI

struct HabitPeersRow: View {
    let peers: [HabitDetailViewModel.PeerUI]
    var body: some View {
        HStack(spacing: 8) {
            Text("Also doing this")
                .foregroundStyle(.gray)
            ZStack {
                HStack(spacing: -6) {
                    ForEach(peers.prefix(3)) { p in
                        avatar(p.avatarURL)
                            .frame(width: 20, height: 20)
                            .overlay(Circle().stroke(Color.black, lineWidth: 1))
                    }
                }
            }
            if peers.count > 3 {
                Text("+\(peers.count-3)")
                    .foregroundStyle(.gray)
                    .font(.footnote)
                    .fontWeight(.medium)
            }
            Spacer()
        }
    }
    private func avatar(_ url: String?) -> some View {
        Group {
            if let s = url, let u = URL(string: SupabaseImageURL.transformed(s, width: 40, quality: 70, resize: "cover")) {
                AsyncImage(url: u) { img in img.resizable().aspectRatio(contentMode: .fill) } placeholder: { Color.gray.opacity(0.3) }
            } else { Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundColor(.white)) }
        }
        .clipShape(Circle())
    }
}

#Preview {
    let peers: [HabitDetailViewModel.PeerUI] = [
        .init(id: UUID(), username: "ava", avatarURL: "https://picsum.photos/seed/ava/100"),
        .init(id: UUID(), username: "ben", avatarURL: "https://picsum.photos/seed/ben/100"),
        .init(id: UUID(), username: "cara", avatarURL: "https://picsum.photos/seed/cara/100"),
        .init(id: UUID(), username: "dan", avatarURL: "https://picsum.photos/seed/dan/100")
    ]
    return ZStack { Color.black.ignoresSafeArea(); HabitPeersRow(peers: peers).padding() }.preferredColorScheme(.dark)
}
