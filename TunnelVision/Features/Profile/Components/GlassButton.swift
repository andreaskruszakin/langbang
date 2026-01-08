import SwiftUI

struct GlassButton: View {
    let title: String
    let systemImage: String
    var action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .fontWeight(.semibold)
                    Text(title)
                        .font(.system(.body, weight: .medium))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.glass)
            .foregroundStyle(.white)
        } else {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                    Text(title)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
            .background(.regularMaterial)
            .clipShape(Capsule())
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
