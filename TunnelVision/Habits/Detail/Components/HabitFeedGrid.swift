import SwiftUI

struct HabitFeedGrid: View {
    let posts: [HabitDetailViewModel.PostTileUI]
    var onTap: (UUID) -> Void = { _ in }

    private let cols = [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]

    var body: some View {
        LazyVGrid(columns: cols, spacing: 4) {
            ForEach(posts) { p in
                Button { onTap(p.id) } label: {
                    ZStack(alignment: .topLeading) {
                        AsyncImage(url: URL(string: SupabaseImageURL.transformed(p.backURL, width: 300, quality: 60))) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().aspectRatio(contentMode: .fill)
                            case .empty:
                                ProgressView()
                            case .failure:
                                Color.gray
                            @unknown default:
                                Color.clear
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                        if let front = p.frontURL {
                            AsyncImage(url: URL(string: SupabaseImageURL.transformed(front, width: 120, quality: 60))) { phase in
                                switch phase {
                                case .success(let image):
                                    image.resizable().aspectRatio(contentMode: .fill)
                                case .empty:
                                    ProgressView()
                                case .failure:
                                    Color.gray.opacity(0.3)
                                @unknown default:
                                    Color.clear
                                }
                            }
                            .frame(width: 48, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay { RoundedRectangle(cornerRadius: 8).stroke(Color.black.opacity(0.8), lineWidth: 2) }
                            .offset(x: 8, y: 8)
                        }
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    let p = HabitDetailViewModel.PostTileUI(id: UUID(), backURL: "https://picsum.photos/seed/back/600/900", frontURL: "https://picsum.photos/seed/front/200/300")
    return ZStack { Color.black.ignoresSafeArea(); ScrollView { HabitFeedGrid(posts: [p,p,p,p,p,p]) }.padding() }.preferredColorScheme(.dark)
}


