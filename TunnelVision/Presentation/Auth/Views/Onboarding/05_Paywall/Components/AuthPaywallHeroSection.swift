import SwiftUI

// MARK: - Hero

struct AuthPaywallHeroSection: View {
    let displayName: String?
    let highlightStyle: LinearGradient

    var body: some View {
        heroHeadline
            .font(.title.weight(.bold))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var heroHeadline: Text {
        let nameText = Text(displayName.map { "\($0), " } ?? "")
            .foregroundStyle(.white)
        let part1 = Text("reclaim 2h")
            .foregroundStyle(highlightStyle)
        let part2 = Text(" every day with habits you’re ")
            .foregroundStyle(.white)
        let part3 = Text("proud of")
            .foregroundStyle(highlightStyle)

        return nameText + part1 + part2 + part3
    }
}
