import SwiftUI

/// Full-screen app background that ignores safe area.
///
/// Usage:
/// ```swift
/// ZStack {
///     AppBackground()
///     // Your content
/// }
/// ```
///
/// Or as a modifier:
/// ```swift
/// ContentView()
///     .appBackground()
/// ```
public struct AppBackground: View {
    public init() {}
    
    public var body: some View {
        BackgroundTokens.appBackground
            .ignoresSafeArea()
    }
}

// MARK: - View Modifier

public struct AppBackgroundModifier: ViewModifier {
    public func body(content: Content) -> some View {
        ZStack {
            AppBackground()
            content
        }
    }
}

public extension View {
    /// Applies the standard app background behind the view.
    func appBackground() -> some View {
        modifier(AppBackgroundModifier())
    }
}

// MARK: - Preview

#Preview("App Background") {
    ZStack {
        AppBackground()
        Text("Content on dark background")
            .foregroundStyle(.white)
    }
}
