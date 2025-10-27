import SwiftUI

struct ProfilePostCard: View {
    let item: ProfileViewModel.PostItem
    var onTap: () -> Void = {}

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                CachedAsyncImage(url: item.backURL, transform: .init(width: 300, quality: 65, resize: "cover")) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: { Color.gray.opacity(0.15) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                CachedAsyncImage(url: item.frontURL, transform: .init(width: 120, quality: 60, resize: "cover")) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: { Color.gray.opacity(0.2) }
                .frame(width: 48, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2) }
                .zIndex(10)
                .offset(x: 8, y: 8)
            }
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .rotationEffect(.degrees(40))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 20, height: 20)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 64))
                        .offset(x: -8, y: 8)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    let sample = ProfileViewModel.PostItem(id: UUID(), backURL: "https://picsum.photos/900/1200", frontURL: "https://picsum.photos/200/300", isPinned: true, likeCount: 6, createdAt: Date())
    return ZStack { Color.black.ignoresSafeArea(); ProfilePostCard(item: sample) }
        .preferredColorScheme(.dark)
}


