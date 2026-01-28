import SwiftUI

enum HabitRowStyle {
    case normal
    case completed
    case skipped

    var titleColor: Color {
        switch self {
        case .normal:
            return .white
        case .completed, .skipped:
            return .gray
        }
    }

    var isStrikethrough: Bool {
        switch self {
        case .normal:
            return false
        case .completed, .skipped:
            return true
        }
    }

    @ViewBuilder
    var backgroundOverlay: some View {
        switch self {
        case .normal:
            EmptyView()
        case .completed:
            tintedOverlay(color: Color(red: 0.64527, green: 0.98864, blue: 0.78765), opacity: 0.1)
        case .skipped:
            tintedOverlay(color: .orange, opacity: 0.08)
        }
    }

    @ViewBuilder
    private func tintedOverlay(color: Color, opacity: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        color.opacity(0.0),
                        color.opacity(opacity)
                    ],
                    startPoint: .center,
                    endPoint: .bottom
                )
            )
    }
}
