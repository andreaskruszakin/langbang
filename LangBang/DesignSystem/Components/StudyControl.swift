import SwiftUI

extension View {
    /// A solid backing keeps labels readable even when the frame underneath is bright.
    func studyControl<S: InsettableShape>(_ shape: S, selected: Bool = false) -> some View {
        foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
            .background(selected ? LBColor.primary : LBColor.sheetRow, in: shape)
            .contentShape(shape)
            .animation(LBMotion.press, value: selected)
    }

    /// The two strokes of the mark stretch into the dark space below it.
    func bangLight(height: CGFloat, run: Double = 1) -> some View {
        var style = SpillStyle.feed
        style.row = 0.70
        style.tint = 0.86
        style.drip = 0.18
        return padding(.horizontal, 10)
            .spill(length: height * 0.88, run: run, style: style)
            .padding(.horizontal, -10)
    }
}
