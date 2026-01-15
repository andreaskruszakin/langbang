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
    
    public init(
        title: String,
        subtitle: String? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Spacing from grabber
            Spacer().frame(height: SheetTokens.grabberSpacing)
            
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.gray)
                    }
                }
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
