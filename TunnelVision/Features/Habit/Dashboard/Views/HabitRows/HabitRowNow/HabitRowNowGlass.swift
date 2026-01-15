import SwiftUI

// MainCardGlass and TrailingCardGlass are now defined in DesignSystem/Cards/GlassCardModifier.swift
// This file is kept for backward compatibility with ApplyGlassID and tv_hidden utilities.

/// Legacy glass effect ID modifier - use GlassEffectIDModifier for new code
struct ApplyGlassID: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content.glassEffectID(id, in: namespace) } else { content }
    }
}

extension View {
    @ViewBuilder func tv_hidden(_ hidden: Bool) -> some View {
        if hidden { self.hidden() } else { self }
    }
}
