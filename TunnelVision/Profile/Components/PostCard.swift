import SwiftUI

struct ProfilePostCard: View {
    let item: ProfileViewModel.PostItem
    var onTap: () -> Void = {}

    private let tileAspectRatio: CGFloat = 190.0 / 250.0
    private let cornerRadius: CGFloat = 12

    var body: some View {
        Button(action: onTap) {
            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                let scaledDimension = Int(max(width, height) * UIScreen.main.scale)

                ZStack(alignment: .topLeading) {
                    CachedAsyncImage(
                        url: item.backURL,
                        transform: .init(width: scaledDimension, quality: 100, resize: "cover")
                    ) { image in
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: width, height: height)
                            .clipped()
                    } placeholder: {
                        Color.gray.opacity(0.15)
                    }

                    if let frontURL = item.frontURL {
                        let overlayWidth = width * 0.32
                        let overlayHeight = overlayWidth / tileAspectRatio
                        CachedAsyncImage(
                            url: frontURL,
                            transform: .init(width: Int(overlayWidth * UIScreen.main.scale), quality: 95, resize: "cover")
                        ) { image in
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: overlayWidth, height: overlayHeight)
                                .clipped()
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        }
                        .padding(8)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(Color.white.opacity(0.08))
                )
            }
        }
        .aspectRatio(tileAspectRatio, contentMode: .fit)
        .buttonStyle(.plain)
    }
}

#Preview {
    let sample = ProfileViewModel.PostItem(
        id: UUID(),
        backURL: "https://picsum.photos/900/1200",
        frontURL: "https://picsum.photos/200/300",
        likeCount: 6,
        createdAt: Date(),
        captureId: UUID(),
        visionId: UUID()
    )
    ZStack { Color.black.ignoresSafeArea(); ProfilePostCard(item: sample) }
        .preferredColorScheme(.dark)
}


