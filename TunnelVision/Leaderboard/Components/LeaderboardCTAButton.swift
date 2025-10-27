import SwiftUI

// White capsule primary button used on LeaderboardView (copied style from PostCompletionButton)
struct LeaderboardCTAButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .symbolRenderingMode(.monochrome)
                    Text(title)
                }
                .font(.headline)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Capsule())
            }
            .buttonStyle(.glass(.clear))
            .background(Color.white, in: Capsule())
        } else {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .symbolRenderingMode(.monochrome)
                    Text(title)
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 50)
            }
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(
            LeaderboardCTAButton(title: "See New Friends", action: {})
                .padding(.horizontal, 16)
        )
        .preferredColorScheme(.dark)
}
