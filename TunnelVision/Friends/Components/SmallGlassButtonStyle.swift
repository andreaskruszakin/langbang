import SwiftUI

/// SmallGlassButtonStyle: capsule glass for small icon/text buttons
struct SmallGlassButtonStyle: ButtonStyle {
    var fixedSize: CGSize = CGSize(width: 36, height: 36)
    var tint: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        let pressedScale: CGFloat = configuration.isPressed ? 0.96 : 1.0
        return Group {
            if #available(iOS 26.0, *) {
                configuration.label
                    .frame(width: fixedSize.width, height: fixedSize.height)
                    .contentShape(Circle())
                    .glassEffect(.regular.tint(tint).interactive(), in: Circle())
                    .scaleEffect(pressedScale)
            } else {
                configuration.label
                    .frame(width: fixedSize.width, height: fixedSize.height)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.08)))
                    .scaleEffect(pressedScale)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: configuration.isPressed)
    }
}


