import SwiftUI

struct CameraTopBar: View {
    let title: String
    let isFlashOn: Bool
    let onToggleFlash: () -> Void
    
    var body: some View {
        HStack {
            Spacer().frame(width: 24)
            Spacer()
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 6)
            Spacer()
            Button(action: onToggleFlash) {
                Image(systemName: isFlashOn ? "bolt.fill" : "bolt.slash.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 39, height: 39)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Flash")
        }
        .padding(.horizontal, 16)
        .padding(.top, 0)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(CameraTopBar(title: "TUNNELVISION", isFlashOn: false, onToggleFlash: {}))
}


