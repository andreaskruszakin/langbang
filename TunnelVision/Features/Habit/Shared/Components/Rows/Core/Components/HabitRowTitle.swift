import SwiftUI
import UIKit

struct HabitRowTitle: View {
    static let lineHeight: CGFloat = UIFont.preferredFont(forTextStyle: .title2).lineHeight

    let text: String
    var color: Color = .white
    var isStrikethrough: Bool = false

    var body: some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .lineLimit(1)
            .strikethrough(isStrikethrough)
            .foregroundStyle(color)
    }
}
