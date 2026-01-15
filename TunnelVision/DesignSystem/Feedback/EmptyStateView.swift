import SwiftUI

/// A flexible empty state view with icon, title, message, and optional action.
///
/// Usage:
/// ```swift
/// EmptyStateView(
///     icon: "tray",
///     title: "No items",
///     message: "Add your first item to get started."
/// )
///
/// EmptyStateView(
///     icon: "person.2",
///     title: "No friends yet",
///     message: "Add friends to see them here.",
///     actionTitle: "Add Friends",
///     action: { showAddFriends = true }
/// )
/// ```
public struct EmptyStateView: View {
    public let icon: String
    public let title: String
    public var message: String? = nil
    public var actionTitle: String? = nil
    public var actionIcon: String? = nil
    public var action: (() -> Void)? = nil
    
    public init(
        icon: String,
        title: String,
        message: String? = nil,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
    }
    
    public var body: some View {
        VStack(spacing: FeedbackTokens.spacing) {
            // Icon with iOS 26 animation
            iconView
            
            // Title
            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            
            // Message
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            // Action button
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 6) {
                        if let actionIcon {
                            Image(systemName: actionIcon)
                        }
                        Text(actionTitle)
                    }
                    .fontWeight(.semibold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.white)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, FeedbackTokens.horizontalPadding)
        .padding(.vertical, FeedbackTokens.verticalPadding)
    }
    
    @ViewBuilder
    private var iconView: some View {
        if #available(iOS 26, *) {
            Image(systemName: icon)
                .font(.system(size: FeedbackTokens.emptyIconSize))
                .foregroundStyle(.white)
                .symbolEffect(.bounce.up.byLayer, options: .nonRepeating)
        } else {
            Image(systemName: icon)
                .font(.system(size: FeedbackTokens.emptyIconSize))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Common Empty States

public extension EmptyStateView {
    /// Empty state for habits
    static func habits(onAdd: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "environments.fill",
            title: "No habits yet",
            message: "Add your first habit to achieve your vision.",
            actionTitle: "Add Habit",
            actionIcon: "plus",
            action: onAdd
        )
    }
    
    /// Empty state for friends
    static func friends(onAdd: (() -> Void)? = nil) -> EmptyStateView {
        EmptyStateView(
            icon: "person.2",
            title: "No friends yet",
            message: "Add friends to see them on the leaderboard.",
            actionTitle: onAdd != nil ? "Add Friends" : nil,
            actionIcon: "plus",
            action: onAdd
        )
    }
    
    /// Empty state for search results
    static func searchResults() -> EmptyStateView {
        EmptyStateView(
            icon: "magnifyingglass",
            title: "No results",
            message: "Try a different search term."
        )
    }
}

// MARK: - Previews

#Preview("Empty State Variants") {
    ScrollView {
        VStack(spacing: 32) {
            EmptyStateView(
                icon: "tray",
                title: "No items",
                message: "Your items will appear here."
            )
            
            Divider()
            
            EmptyStateView.habits { }
            
            Divider()
            
            EmptyStateView.friends { }
            
            Divider()
            
            EmptyStateView.searchResults()
        }
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
