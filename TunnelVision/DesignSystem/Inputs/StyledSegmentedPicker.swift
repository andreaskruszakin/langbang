import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A high-fidelity segmented picker that supports custom styling without global appearance hacks.
///
/// Usage:
/// ```swift
/// StyledSegmentedPicker(
///     selection: $selection,
///     items: HabitType.allCases,
///     titleMapper: { $0.rawValue.capitalized }
/// )
/// ```
public struct StyledSegmentedPicker<T: Hashable>: View {
    @Binding var selection: T
    let items: [T]
    let titleMapper: (T) -> String
    
    // Style properties
    public var height: CGFloat = 32
    public var backgroundColor: Color = .clear
    public var selectedTintColor: Color? = nil
    public var normalForegroundColor: Color = .white.opacity(0.6)
    public var selectedForegroundColor: Color = .white
    public var font: Font = .system(size: 15, weight: .medium)
    
    public init(
        selection: Binding<T>,
        items: [T],
        titleMapper: @escaping (T) -> String,
        height: CGFloat = 32,
        backgroundColor: Color = .clear,
        selectedTintColor: Color? = nil,
        normalForegroundColor: Color = .white.opacity(0.6),
        selectedForegroundColor: Color = .white,
        font: Font = .system(size: 15, weight: .medium)
    ) {
        self._selection = selection
        self.items = items
        self.titleMapper = titleMapper
        self.height = height
        self.backgroundColor = backgroundColor
        self.selectedTintColor = selectedTintColor
        self.normalForegroundColor = normalForegroundColor
        self.selectedForegroundColor = selectedForegroundColor
        self.font = font
    }

    #if canImport(UIKit)
    @available(*, deprecated, message: "Use the SwiftUI.Font initializer instead.")
    public init(
        selection: Binding<T>,
        items: [T],
        titleMapper: @escaping (T) -> String,
        height: CGFloat = 32,
        backgroundColor: Color = .clear,
        selectedTintColor: Color? = nil,
        normalForegroundColor: Color = .white.opacity(0.6),
        selectedForegroundColor: Color = .white,
        font: UIFont
    ) {
        self.init(
            selection: selection,
            items: items,
            titleMapper: titleMapper,
            height: height,
            backgroundColor: backgroundColor,
            selectedTintColor: selectedTintColor,
            normalForegroundColor: normalForegroundColor,
            selectedForegroundColor: selectedForegroundColor,
            font: Font.custom(font.fontName, size: font.pointSize, relativeTo: .body)
        )
    }
    #endif
    
    public var body: some View {
        Picker("", selection: $selection) {
            ForEach(items, id: \.self) { item in
                Text(titleMapper(item))
                    .font(font)
                    .foregroundStyle(item == selection ? selectedForegroundColor : normalForegroundColor)
                    .tag(item)
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .tint(selectedTintColor ?? Color.accentColor)
        .frame(height: height)
        .background(backgroundColor, in: Capsule())
    }
}

// MARK: - Previews

#Preview("Styled Segmented Picker") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 20) {
            StyledSegmentedPicker(
                selection: .constant("Track"),
                items: ["Track", "Timer", "Schedule"],
                titleMapper: { $0 }
            )
            
            StyledSegmentedPicker(
                selection: .constant("Habits"),
                items: ["Streaks", "Habits"],
                titleMapper: { $0 },
                height: 44,
                backgroundColor: .white.opacity(0.08),
                selectedTintColor: .white.opacity(0.16)
            )
        }
        .padding()
    }
}
