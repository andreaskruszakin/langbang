import SwiftUI

/// A picker-style row used in forms for selecting values.
/// Displays title + optional value with chevron, and optional helper text below.
///
/// Usage:
/// ```swift
/// PickerRow(title: "Vision", value: "Health", emoji: "🏃") { showPicker = true }
/// PickerRow(title: "Block Apps", value: "5 apps", helperText: "Apps blocked during habit") { }
/// ```
public struct PickerRow: View {
    public let title: String
    public var value: String? = nil
    public var emoji: String? = nil
    public var helperText: String? = nil
    public var helperIcon: String? = nil
    public var isLoading: Bool = false
    public let action: () -> Void
    
    public init(
        title: String,
        value: String? = nil,
        emoji: String? = nil,
        helperText: String? = nil,
        helperIcon: String? = nil,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.value = value
        self.emoji = emoji
        self.helperText = helperText
        self.helperIcon = helperIcon
        self.isLoading = isLoading
        self.action = action
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Main row
            Button(action: action) {
                HStack {
                    Text(title)
                        .font(.system(.title3))
                        .foregroundStyle(.white)
                    
                    Spacer()
                    
                    HStack(spacing: 4) {
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.8)
                                .tint(.gray)
                        } else {
                            valueView
                        }
                        
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.gray)
                    }
                }
                .padding(.vertical, RowTokens.verticalPadding)
                .padding(.horizontal, RowTokens.horizontalPadding)
            }
            .buttonStyle(.plain)
            .background(RowTokens.backgroundLight)
            .clipShape(RoundedRectangle(cornerRadius: CardTokens.cornerRadiusXL, style: .continuous))
            
            // Helper text (if provided)
            if let helperText {
                PickerHelperText(text: helperText, icon: helperIcon)
            }
        }
    }
    
    @ViewBuilder
    private var valueView: some View {
        if let value, !value.isEmpty {
            if let emoji, !emoji.isEmpty {
                Text(emoji)
            }
            Text(value)
                .font(.system(.callout))
                .foregroundStyle(.gray)
        } else {
            Text("None")
                .font(.system(.callout))
                .foregroundStyle(.gray)
        }
    }
}

// MARK: - Helper Text Component

/// Helper text displayed below a picker row
public struct PickerHelperText: View {
    public let text: String
    public var icon: String? = nil
    
    public init(text: String, icon: String? = nil) {
        self.text = text
        self.icon = icon
    }
    
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(text)
                .font(.footnote)
                .fontWeight(.medium)
        }
        .foregroundStyle(.gray)
    }
}

// MARK: - Previews

#Preview("Picker Row Variants") {
    VStack(spacing: 16) {
        PickerRow(
            title: "Vision",
            value: "Health",
            emoji: "🏃",
            helperText: "The goal behind this habit",
            helperIcon: "mountain.2"
        ) {}
        
        PickerRow(
            title: "Block Apps",
            value: "5 apps",
            helperText: "Apps blocked during habit",
            helperIcon: "hand.raised.fill"
        ) {}
        
        PickerRow(title: "Category", value: nil) {}
        
        PickerRow(title: "Loading", isLoading: true) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
