import SwiftUI

/// Card that used to reflect the current Screen Time selection and route to the picker.
/// Now kept only as a lightweight wrapper around a generic tap action.
struct VisionAppsCard: View {
    var onEdit: () -> Void

    var body: some View {
        Button(action: onEdit) {
            HStack(spacing: 16) {
                Image(systemName: "apps.iphone")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Select Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("App blocking is coming soon.")
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VisionAppsCard(onEdit: {})
            .padding()
    }
    .preferredColorScheme(.dark)
}
