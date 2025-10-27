import SwiftUI

// White capsule primary button used on PostCompletionView
struct PostCompletionButton: View {
    let title: String
    var trailingArrow: Bool = true
    var action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Text(title)
                    if trailingArrow { Text("→") }
                }
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, minHeight: 50)
                .contentShape(Capsule())
            }
            .buttonStyle(.glass(.clear))
            .background(Color.white, in: Capsule())
        } else {
            // Fallback on earlier versions
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(
            PostCompletionButton(title: "Send", action: {})
                .padding(.horizontal, 16)
        )
        .preferredColorScheme(.dark)
}


