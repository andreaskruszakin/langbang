import SwiftUI

struct MainCardGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(
                .regular.tint(Color.black.opacity(0.3)),
                in: .rect(cornerRadius: 16.0)
            )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(0.3))
                )
        }
    }
}

struct TrailingCardGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Color.black.opacity(0.3)).interactive(),
                                in: .rect(cornerRadius: 16)
            )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(0.3))
                )
        }
    }
}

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
