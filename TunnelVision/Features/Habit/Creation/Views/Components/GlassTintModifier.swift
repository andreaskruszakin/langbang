import SwiftUI

// Color token moved to CardTokens.materialTint in DesignSystem/Cards/CardTokens.swift

extension View {
    /// Apply a subtle glass tint overlay
    @ViewBuilder func glassTint() -> some View {
        if #available(iOS 26.0, *) {
            self.overlay(
                RoundedRectangle(cornerRadius: CardTokens.cornerRadiusXL, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
        } else {
            self.background(.ultraThinMaterial)
        }
    }
}


