import SwiftUI

struct VisionPickerRow: View {
    var onTap: () -> Void
    var value: String?
    var emoji: String?
    var helperText: String? = nil
    var showHelperIcon: Bool = true

    var body: some View {
        PickerRow(
            title: "Vision",
            value: value,
            emoji: emoji,
            helperText: helperText ?? "Vision: the goal behind this habit.",
            helperIcon: showHelperIcon ? "mountain.2" : nil,
            action: onTap
        )
    }
}

/// Legacy helper text - now use PickerHelperText from DesignSystem
struct VisionHelperText: View {
    var text: String = "Vision: the goal behind this habit."
    var showIcon: Bool = true

    var body: some View {
        PickerHelperText(text: text, icon: showIcon ? "mountain.2" : nil)
    }
}
