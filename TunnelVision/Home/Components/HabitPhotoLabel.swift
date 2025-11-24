import SwiftUI

struct HabitPhotoLabel: View {
    let text: String

    @State private var offsetRatio: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            Text(text)
                .font(.system(.callout))
                .foregroundStyle(.white.opacity(0.82))
                .scaleEffect(0.85 + 0.15 * (1 - abs(offsetRatio)))
                .blur(radius: 6 * abs(offsetRatio))
                .frame(maxWidth: .infinity, alignment: .leading)
                .onAppear { update(geo) }
                .onChange(of: geo.frame(in: .global)) { _, _ in update(geo) }
        }
        .frame(height: 22)
    }

    private func update(_ geo: GeometryProxy) {
        let midX = geo.frame(in: .global).midX
        let screenMid = UIScreen.main.bounds.midX
        let maxDelta = UIScreen.main.bounds.width
        let ratio = max(-1, min(1, (midX - screenMid) / maxDelta))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            offsetRatio = CGFloat(ratio)
        }
    }
}

#Preview {
    HabitPhotoLabel(text: "Content Creation")
        .padding()
        .background(Color.black)
}


