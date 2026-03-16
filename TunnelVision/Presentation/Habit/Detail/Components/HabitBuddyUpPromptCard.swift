import SwiftUI

struct HabitBuddyUpPromptCard: View {
    let onTap: () -> Void

    var body: some View {
        InsightCardContainer(
            gradient: LinearGradient(
                colors: [
                    Color(white: 0.10),
                    Color(white: 0.07),
                    Color(white: 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Buddy up with a friend")
                        .font(.system(.headline, weight: .semibold))
                        .foregroundStyle(.white)

                    Text("Doing it together makes this habit easier to keep.")
                        .font(.system(.footnote, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                Button("Add", action: onTap)
                    .font(.system(.headline, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(.white, in: Capsule())
            }
        }
    }
}

#Preview("Buddy Up Prompt") {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitBuddyUpPromptCard(onTap: {})
            .padding(16)
    }
    .preferredColorScheme(.dark)
}
