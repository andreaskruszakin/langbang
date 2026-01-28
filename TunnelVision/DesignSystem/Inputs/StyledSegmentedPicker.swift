import SwiftUI
import UIKit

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
    public var font: UIFont = .systemFont(ofSize: 15, weight: .medium)
    
    public init(
        selection: Binding<T>,
        items: [T],
        titleMapper: @escaping (T) -> String,
        height: CGFloat = 32,
        backgroundColor: Color = .clear,
        selectedTintColor: Color? = nil,
        normalForegroundColor: Color = .white.opacity(0.6),
        selectedForegroundColor: Color = .white,
        font: UIFont = .systemFont(ofSize: 15, weight: .medium)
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
    
    public var body: some View {
        SegmentedControlRepresentable(
            selection: $selection,
            items: items,
            titleMapper: titleMapper,
            backgroundColor: backgroundColor,
            selectedTintColor: selectedTintColor,
            normalForegroundColor: normalForegroundColor,
            selectedForegroundColor: selectedForegroundColor,
            font: font
        )
        .frame(height: height)
    }
}

private struct SegmentedControlRepresentable<T: Hashable>: UIViewRepresentable {
    @Binding var selection: T
    let items: [T]
    let titleMapper: (T) -> String
    let backgroundColor: Color
    let selectedTintColor: Color?
    let normalForegroundColor: Color
    let selectedForegroundColor: Color
    let font: UIFont

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: items.map { titleMapper($0) })
        
        // Initial selection
        if let index = items.firstIndex(of: selection) {
            control.selectedSegmentIndex = index
        }
        
        updateStyling(control)
        
        control.addTarget(context.coordinator, action: #selector(Coordinator.valueChanged(_:)), for: .valueChanged)
        
        return control
    }

    func updateUIView(_ uiView: UISegmentedControl, context: Context) {
        if let index = items.firstIndex(of: selection), uiView.selectedSegmentIndex != index {
            uiView.selectedSegmentIndex = index
        }
        updateStyling(uiView)
    }
    
    private func updateStyling(_ control: UISegmentedControl) {
        control.backgroundColor = UIColor(backgroundColor)
        if let selectedTintColor {
            control.selectedSegmentTintColor = UIColor(selectedTintColor)
        }
        
        // Text attributes
        control.setTitleTextAttributes([
            .foregroundColor: UIColor(selectedForegroundColor),
            .font: font
        ], for: .selected)
        
        control.setTitleTextAttributes([
            .foregroundColor: UIColor(normalForegroundColor),
            .font: font
        ], for: .normal)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator: NSObject {
        let parent: SegmentedControlRepresentable<T>

        init(parent: SegmentedControlRepresentable<T>) {
            self.parent = parent
        }

        @objc func valueChanged(_ sender: UISegmentedControl) {
            let index = sender.selectedSegmentIndex
            if index >= 0 && index < parent.items.count {
                parent.selection = parent.items[index]
            }
        }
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
