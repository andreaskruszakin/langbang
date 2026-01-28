import SwiftUI

/// A container for sheet content with standard styling and drag indicator.
///
/// Usage:
/// ```swift
/// SheetContainer {
///     SheetHeader(title: "Options")
///     // Content
/// }
/// .presentationDetents([.medium])
/// ```
public struct SheetContainer<Content: View>: View {
    public var backgroundColor: Color = .black
    public var horizontalPadding: CGFloat = SheetTokens.contentPadding
    @ViewBuilder public let content: () -> Content
    
    public init(
        backgroundColor: Color = .black,
        horizontalPadding: CGFloat = SheetTokens.contentPadding,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.backgroundColor = backgroundColor
        self.horizontalPadding = horizontalPadding
        self.content = content
    }
    
    public var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, horizontalPadding)
        }
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Sheet Modifier

/// Modifier to apply standard sheet styling
public struct SheetStyleModifier: ViewModifier {
    public func body(content: Content) -> some View {
        content
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
    }
}

public extension View {
    /// Applies standard sheet styling (drag indicator + dark mode)
    func sheetStyle() -> some View {
        modifier(SheetStyleModifier())
    }
}

// MARK: - Drag Interceptor

/// A clear overlay for intercepting drag gestures on sheets.
///
/// Usage:
/// ```swift
/// .overlay(alignment: .top) {
///     SheetDragInterceptor(isDirty: hasChanges) {
///         // Show confirmation
///     } onDismiss: {
///         dismiss()
///     }
/// }
/// ```
public struct SheetDragInterceptor: View {
    public var isDirty: Bool = false
    public var onDirtyDrag: (() -> Void)? = nil
    public var onDismiss: (() -> Void)? = nil
    
    public init(
        isDirty: Bool = false,
        onDirtyDrag: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.isDirty = isDirty
        self.onDirtyDrag = onDirtyDrag
        self.onDismiss = onDismiss
    }
    
    public var body: some View {
        Color.clear
            .frame(height: SheetTokens.dragInterceptorHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        if value.translation.height > 50 {
                            if isDirty {
                                onDirtyDrag?()
                            } else {
                                onDismiss?()
                            }
                        }
                    }
            )
    }
}

// MARK: - Preview

#Preview("Sheet Container") {
    SheetContainer {
        SheetHeader(title: "Select Option")
        
        VStack(spacing: 12) {
            Text("Option 1")
            Text("Option 2")
            Text("Option 3")
        }
        .padding(.top, 16)
        
        Spacer()
    }
}
