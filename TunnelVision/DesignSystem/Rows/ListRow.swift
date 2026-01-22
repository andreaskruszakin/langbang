import SwiftUI

/// Accessory type for ListRow trailing content
public enum ListRowAccessory {
    /// Chevron arrow (default for navigation)
    case chevron
    /// Custom value text
    case value(String)
    /// Chevron with value text
    case valueWithChevron(String)
    /// No accessory
    case none
    /// Custom view
    case custom(AnyView)
}

/// A reusable list row with icon, title, and accessory.
///
/// Usage:
/// ```swift
/// ListRow(icon: "star", title: "Favorites") { print("tapped") }
/// ListRow(icon: "gear", title: "Settings", accessory: .valueWithChevron("On")) { }
/// ```
public struct ListRow: View {
    public let icon: String
    public let title: String
    public var subtitle: String? = nil
    public var accessory: ListRowAccessory = .chevron
    public var showBackground: Bool = true
    public let action: () -> Void
    
    public init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        accessory: ListRowAccessory = .chevron,
        showBackground: Bool = true,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.accessory = accessory
        self.showBackground = showBackground
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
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
                
                // Accessory
                accessoryView
            }
            .padding(.vertical, RowTokens.verticalPadding)
            .padding(.horizontal, RowTokens.horizontalPadding)
        }
        .buttonStyle(.plain)
        .background(showBackground ? RowTokens.background : Color.clear)
    }
    
    @ViewBuilder
    private var accessoryView: some View {
        switch accessory {
        case .chevron:
            Image(systemName: "chevron.right")
                .font(.system(size: RowTokens.accessoryIconSize, weight: .semibold))
                .foregroundStyle(RowTokens.secondaryColor)
        
        case .value(let text):
            Text(text)
                .font(RowTokens.valueFont)
                .foregroundStyle(RowTokens.secondaryColor)
        
        case .valueWithChevron(let text):
            HStack(spacing: 8) {
                Text(text)
                    .font(RowTokens.valueFont)
                    .foregroundStyle(RowTokens.secondaryColor)
                Image(systemName: "chevron.right")
                    .font(.system(size: RowTokens.accessoryIconSize, weight: .semibold))
                    .foregroundStyle(RowTokens.secondaryColor)
            }
        
        case .none:
            EmptyView()
        
        case .custom(let view):
            view
        }
    }
}

// MARK: - Legacy Compatibility

/// Backward-compatible typealias
public typealias SettingsRow = ListRow

// MARK: - Convenience Initializers

public extension ListRow {
    /// Create a row with a value displayed next to chevron
    init(
        icon: String,
        title: String,
        value: String?,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = nil
        self.accessory = value.map { .valueWithChevron($0) } ?? .chevron
        self.showBackground = true
        self.action = action
    }
}

// MARK: - Previews

#Preview("List Row Variants") {
    VStack(spacing: 1) {
        ListRow(icon: "star.fill", title: "Favorites") {}
        
        ListRow(icon: "gear", title: "Settings", accessory: .valueWithChevron("On")) {}
        
        ListRow(icon: "bell.fill", title: "Notifications", subtitle: "Manage alerts") {}
        
        ListRow(icon: "person.fill", title: "Account", accessory: .value("Pro")) {}
        
        ListRow(icon: "arrow.right.square", title: "Share", accessory: .none) {}
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
