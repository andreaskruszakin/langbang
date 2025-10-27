import SwiftUI

struct HabitPhotoPanel: View {
    let imageURL: String
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        CachedAsyncImage(url: imageURL) { image in
            image.resizable().aspectRatio(contentMode: .fill)
        } placeholder: {
            Color(.secondarySystemFill)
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


