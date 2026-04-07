import SwiftUI

struct LimitsCompactSheetModifier: ViewModifier {
    @Binding var contentHeight: CGFloat

    var minHeight: CGFloat = 320
    var maxHeight: CGFloat = 520

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(heightReader)
            .presentationDetents([.height(contentHeight)])
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.scrolls)
            .preferredColorScheme(.dark)
    }

    private var heightReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear {
                    contentHeight = clamped(proxy.size.height)
                }
                .onChange(of: proxy.size.height) { _, newValue in
                    contentHeight = clamped(newValue)
                }
        }
    }

    private func clamped(_ height: CGFloat) -> CGFloat {
        max(minHeight, min(maxHeight, height))
    }
}

extension View {
    func limitsCompactSheet(
        contentHeight: Binding<CGFloat>,
        minHeight: CGFloat = 320,
        maxHeight: CGFloat = 520
    ) -> some View {
        modifier(
            LimitsCompactSheetModifier(
                contentHeight: contentHeight,
                minHeight: minHeight,
                maxHeight: maxHeight
            )
        )
    }
}
