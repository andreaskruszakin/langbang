import SwiftUI

/// A reusable row with a toggle switch.
///
/// Usage:
/// ```swift
/// ToggleRow(icon: "bell.fill", title: "Notifications", isOn: $notificationsEnabled)
/// ToggleRow(icon: "lock.fill", title: "Privacy", subtitle: "Show on profile", isOn: $isPublic)
/// ```
public struct ToggleRow: View {
    public let icon: String
    public let title: String
    public var subtitle: String? = nil
    @Binding public var isOn: Bool
    public var tint: Color = RowTokens.toggleTint
    public var showBackground: Bool = true
    public var onChange: ((Bool) -> Void)? = nil
    
    @State private var hapticTrigger = false
    
    public init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        isOn: Binding<Bool>,
        tint: Color = RowTokens.toggleTint,
        showBackground: Bool = true,
        onChange: ((Bool) -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.tint = tint
        self.showBackground = showBackground
        self.onChange = onChange
    }
    
    public var body: some View {
        HStack(spacing: 0) {
            // Icon
            Image(systemName: icon)
                .font(.system(size: RowTokens.iconSize))
                .foregroundStyle(.white)
                .frame(width: RowTokens.iconWidth)
            
            // Title & Subtitle
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RowTokens.titleFont)
                    .foregroundStyle(.white)
                
                if let subtitle {
                    Text(subtitle)
                        .font(RowTokens.captionFont)
                        .foregroundStyle(RowTokens.secondaryColor)
                }
            }
            
            Spacer()
            
            // Toggle
            Toggle("", isOn: Binding(
                get: { isOn },
                set: { newValue in
                    isOn = newValue
                    hapticTrigger.toggle()
                    onChange?(newValue)
                }
            ))
            .labelsHidden()
            .tint(tint)
            .sensoryFeedback(.selection, trigger: hapticTrigger)
        }
        .padding(.vertical, RowTokens.verticalPadding)
        .padding(.horizontal, RowTokens.horizontalPadding)
        .background(showBackground ? RowTokens.background : Color.clear)
    }
}

// MARK: - Previews

#Preview("Toggle Row Variants") {
    VStack(spacing: 1) {
        ToggleRow(
            icon: "bell.fill",
            title: "Notifications",
            isOn: .constant(true)
        )
        
        ToggleRow(
            icon: "lock.fill",
            title: "Privacy",
            subtitle: "Show habits on profile",
            isOn: .constant(false)
        )
        
        ToggleRow(
            icon: "moon.fill",
            title: "Dark Mode",
            isOn: .constant(true),
            tint: .blue
        )
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
