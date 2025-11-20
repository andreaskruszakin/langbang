import SwiftUI

struct QuietMomentCard: View {
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.white)
                .padding(4)

            Text("A quiet moment.")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Capture where your flow is today.")
                .font(.subheadline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        QuietMomentCard()
            .padding()
    }
    .preferredColorScheme(.dark)
}
