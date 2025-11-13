import SwiftUI

struct VisionPickerRow: View {
    var onTap: () -> Void
    var value: String?
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Vision").font(.system(.title3))
                Spacer()
                HStack(spacing: 4) {
                    Text(value ?? "None").font(.system(.callout)).foregroundStyle(.gray)
                    Image(systemName: "chevron.right").foregroundStyle(.gray)
                }
            }
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onTapGesture { onTap() }
    }
}


