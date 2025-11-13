import SwiftUI

// MARK: - Danger Button (Logout)
struct DangerButton: View {
    let title: String
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isBusy {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .red))
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                } else {
                    Text(title).font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                }
            }
        }
        .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
        .cornerRadius(16)
        .padding(.horizontal, 16)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        DangerButton(title: "Log Out", isBusy: false, action: {})
            .padding(.top, 40)
    }.preferredColorScheme(.dark)
}


