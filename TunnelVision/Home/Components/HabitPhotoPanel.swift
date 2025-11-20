import SwiftUI

struct HabitPhotoPanel: View {
    let imageURL: String
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        GeometryReader { geo in
            let targetWidth = geo.size.width
            let targetHeight = geo.size.height
            let maxDimension = max(targetWidth, targetHeight)
            let scaledWidth = Int(maxDimension * UIScreen.main.scale)
            CachedAsyncImage(
                url: imageURL,
                transform: .init(width: scaledWidth,
                                 quality: 100,
                                 resize: "cover")
            ) { image in
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: targetWidth, height: targetHeight)
                    .clipped()
            } placeholder: {
                Color(.secondarySystemFill)
            }
            .drawingGroup()
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.1)))
    }
}


#Preview("HabitPhotoPanel") {
    return HabitPhotoPanel(imageURL: "https://picsum.photos/400/600", width: 190, height: 250)
        .padding()
        .background(Color.black)
}


