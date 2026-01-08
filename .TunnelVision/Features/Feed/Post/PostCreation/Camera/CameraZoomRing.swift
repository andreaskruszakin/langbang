import SwiftUI

struct CameraZoomRing: View {
    let zoomText: String
    let isFrontCamera: Bool
    let zoomFactor: CGFloat
    let onToggle: () -> Void
    
    var body: some View {
        VStack {
            Spacer()
            Button(action: { withAnimation(.easeInOut(duration: 0.25)) { onToggle() } }) {
                Group {
                    if isFrontCamera {
                        Image(systemName: zoomFactor > 1.1 ? "arrow.up.right.and.arrow.down.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 18, weight: .semibold))
                    } else {
                        Text(zoomText)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                    }
                }
                .foregroundStyle(.white)
                .frame(width: 39, height: 39)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 64))
            }
            .padding(.bottom, 16)
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(CameraZoomRing(zoomText: "1x", isFrontCamera: false, zoomFactor: 1.0, onToggle: {}))
}


