import SwiftUI

struct GlassButton: View {
    let title: String
    let systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.titleAndIcon)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(.primary)
                .contentShape(Capsule())
        }
        .modifier(GlassButtonStyleModifier())
        .padding(.vertical, 4)
    }
}

private struct GlassButtonStyleModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // Use the system Liquid Glass prominent button style on iOS 26+
            content
                .buttonStyle(.glass)
                // Ensure the style reads the intended shape
                .contentShape(Capsule())
        } else {
            // Fallback for older OS versions
            content
                .buttonStyle(.plain)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
                .contentShape(Capsule())
        }
    }
}

#Preview {
    ZStack {
        GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up.fill", action: {})
            .padding()
    }
    .preferredColorScheme(.dark)
}
