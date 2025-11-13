import SwiftUI

private extension Color {
    static var tvGlassTint: Color { Color(red: 0.47059, green: 0.47059, blue: 0.50813, opacity: 0.1) }
}

extension View {
    @ViewBuilder func glassTint() -> some View {
        if #available(iOS 26.0, *) {
            if #available(iOS 18.0, *) {
                self
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            } else {
                self
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            }
        } else {
            self.background(.ultraThinMaterial)
        }
    }
}


