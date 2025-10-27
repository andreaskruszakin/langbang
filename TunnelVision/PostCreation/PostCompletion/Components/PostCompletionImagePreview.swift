import SwiftUI

// Full-bleed main image with optional selfie overlay (used in PostCompletionView)
struct PostCompletionImagePreview: View {
    let primaryImage: UIImage?
    let selfieImage: UIImage?
    var useFakePhotos: Bool = false
    var height: CGFloat = 540

    // Remote placeholders for design previews
    private let samplePrimaryURL = URL(string: "https://firebasestorage.googleapis.com/v0/b/play-app-gen2.appspot.com/o/teams%2FIBnJIy0426k16fjO36rY%2FsharedAssets%2F3e8d5fb2f6f800CfaoR-raw.heic?alt=media&token=bc24929a-bb39-4dd8-84b8-04b2c10ff5d5")
    private let sampleSelfieURL = URL(string: "https://firebasestorage.googleapis.com/v0/b/play-app-gen2.appspot.com/o/teams%2FIBnJIy0426k16fjO36rY%2FsharedAssets%2F3e8d6033b5f400NPfEc-raw.jpeg?alt=media&token=017ac856-624c-4cca-8977-bcfbf3c8ba03")

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Background (placeholder or real)
            Group {
                if useFakePhotos, let url = samplePrimaryURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image): image.resizable().scaledToFill()
                        case .failure(_): Color.black
                        case .empty: ProgressView()
                        @unknown default: Color.black
                        }
                    }
                } else if let img = primaryImage {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    Color.black
                }
            }
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
            .clipped()

            // Selfie overlay 123x164 with black stroke
            if useFakePhotos || selfieImage != nil {
                Group {
                    if useFakePhotos, let url = sampleSelfieURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image): image.resizable().scaledToFill()
                            case .failure(_): Color.gray
                            case .empty: ProgressView()
                            @unknown default: Color.gray
                            }
                        }
                    } else if let s = selfieImage {
                        Image(uiImage: s).resizable().scaledToFill()
                    }
                }
                .frame(width: 123, height: 164)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black, lineWidth: 2))
                .offset(x: 16, y: 16)
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        .clipShape(RoundedRectangle(cornerRadius: 32.0))
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(
            PostCompletionImagePreview(primaryImage: nil, selfieImage: nil, useFakePhotos: true)
        )
        .preferredColorScheme(.dark)
}
