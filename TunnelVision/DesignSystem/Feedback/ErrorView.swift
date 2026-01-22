import SwiftUI

/// An error state view with message and retry action.
///
/// Usage:
/// ```swift
/// ErrorView(
///     title: "Something went wrong",
///     message: "Network unavailable. Please try again.",
///     onRetry: { await loadData() }
/// )
/// ```
public struct ErrorView: View {
    public var icon: String = "exclamationmark.triangle"
    public var title: String = "Something went wrong"
    public var message: String
    public var retryTitle: String = "Try Again"
    public var onRetry: (() -> Void)? = nil
    
    public init(
        icon: String = "exclamationmark.triangle",
        title: String = "Something went wrong",
        message: String,
        retryTitle: String = "Try Again",
        onRetry: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }
    
    public var body: some View {
        VStack(spacing: FeedbackTokens.spacing) {
            // Icon
            Image(systemName: icon)
                .font(.system(size: FeedbackTokens.errorIconSize))
                .foregroundStyle(FeedbackTokens.warningColor)
            
            // Title
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            
            // Message
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            // Retry button
            if let onRetry {
                Button(action: onRetry) {
                    Text(retryTitle)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, FeedbackTokens.horizontalPadding)
        .padding(.vertical, FeedbackTokens.verticalPadding)
    }
}

// MARK: - Common Error States

public extension ErrorView {
    /// Network error with retry
    static func network(onRetry: @escaping () -> Void) -> ErrorView {
        ErrorView(
            icon: "wifi.slash",
            title: "No Connection",
            message: "Please check your internet connection and try again.",
            onRetry: onRetry
        )
    }
    
    /// Generic loading error
    static func loadFailed(message: String = "Failed to load data.", onRetry: @escaping () -> Void) -> ErrorView {
        ErrorView(
            title: "Couldn't Load",
            message: message,
            onRetry: onRetry
        )
    }
}

// MARK: - Previews

#Preview("Error View Variants") {
    ScrollView {
        VStack(spacing: 32) {
            ErrorView(
                title: "Couldn't load habits",
                message: "Network unavailable. Please try again."
            ) { }
            
            Divider()
            
            ErrorView.network { }
            
            Divider()
            
            ErrorView.loadFailed(message: "Something went wrong.") { }
        }
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
