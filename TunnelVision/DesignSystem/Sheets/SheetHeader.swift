import SwiftUI

/// A standard header for bottom sheets with title and optional close button.
///
/// Usage:
/// ```swift
/// SheetHeader(title: "Select Option")
/// SheetHeader(title: "Edit", onClose: { dismiss() })
/// ```
public struct SheetHeader: View {
    public let title: String
    public var subtitle: String? = nil
    public var onClose: (() -> Void)? = nil
    public var closeButtonTitle: String? = nil
    public var isCentered: Bool = false
    public var titleFont: Font = .title2.bold()
    public var topPadding: CGFloat = SheetTokens.grabberSpacing
    
    public init(
        title: String,
        subtitle: String? = nil,
        onClose: (() -> Void)? = nil,
        closeButtonTitle: String? = nil,
        isCentered: Bool = false,
        titleFont: Font = .title2.bold(),
        topPadding: CGFloat = SheetTokens.grabberSpacing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
        self.closeButtonTitle = closeButtonTitle
        self.isCentered = isCentered
        self.titleFont = titleFont
        self.topPadding = topPadding
    }
    
    public var body: some View {
        VStack(alignment: isCentered ? .center : .leading, spacing: 4) {
            // Spacing from grabber
            Spacer().frame(height: topPadding)
            
            HStack {
                if isCentered && onClose != nil {
                    trailingView.opacity(0).accessibilityHidden(true)
                    Spacer()
                }
                
                VStack(alignment: isCentered ? .center : .leading, spacing: 2) {
                    Text(title)
                        .font(titleFont)
                        .foregroundStyle(.white)
                    
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.6)) // Match original opacity
                            .multilineTextAlignment(isCentered ? .center : .leading)
                    }
                }
                .frame(maxWidth: isCentered ? .infinity : nil, alignment: isCentered ? .center : .leading)
                
                if isCentered {
                    if onClose != nil {
                        Spacer()
                        trailingView
                    }
                } else {
                    Spacer()
                    if onClose != nil {
                        trailingView
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var trailingView: some View {
        Button(action: { onClose?() }) {
            if let closeButtonTitle {
                Text(closeButtonTitle)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.blue) // Standard trailing action color
            } else {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.gray)
            }
        }
    }
}

// MARK: - Preview

#Preview("Sheet Header") {
    ZStack {
        AppBackground()
        VStack(spacing: 32) {
            SheetHeader(title: "Select Goal")
            
            Divider()
            
            SheetHeader(title: "Edit Habit", subtitle: "Make changes to your habit")
            
            Divider()
            
            SheetHeader(title: "Settings", onClose: {})
        }
        .padding()
    }
}
