import SwiftUI

/// A flexible sentence view that adapts to different text lengths
/// Displays "I am [identity] so I [action]" with intelligent wrapping
struct FlexibleSentenceView: View {
    let identity: String
    let action: String
    let onIdentityTap: (() -> Void)?
    let onActionTap: (() -> Void)?
    
    // Configuration for different display modes
    enum Mode {
        case interactive        // Both identity and action are tappable
        case identityOnly      // Only identity is tappable (action shows placeholder)
        case actionOnly        // Only action is tappable (identity shows placeholder)
        case readonly          // Neither is tappable (both show actual values)
    }
    
    let mode: Mode
    
    init(
        identity: String,
        action: String,
        mode: Mode = .interactive,
        onIdentityTap: (() -> Void)? = nil,
        onActionTap: (() -> Void)? = nil
    ) {
        self.identity = identity
        self.action = action
        self.mode = mode
        self.onIdentityTap = onIdentityTap
        self.onActionTap = onActionTap
    }
    
    var body: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 4) {
                // Calculate if everything fits on one line
                let singleLineWidth = estimatedWidth(for: "I am \(displayIdentity) so I \(displayAction)")
                
                if singleLineWidth <= geometry.size.width {
                    // Single line layout
                    HStack(spacing: 8) {
                        Text("I am")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(Color.gray.opacity(0.8))
                        
                        createIdentityText()
                        
                        Text("so I")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(Color.gray.opacity(0.8))
                        
                        createActionText()
                        
                        Spacer()
                    }
                } else {
                    // Multi-line layout - intelligent wrapping
                    let firstLineWidth = estimatedWidth(for: "I am \(displayIdentity)")
                    
                    if firstLineWidth <= geometry.size.width {
                        // "I am identity" fits on first line
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("I am")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(Color.gray.opacity(0.8))
                                
                                createIdentityText()
                                
                                Spacer()
                            }
                            
                            HStack(spacing: 8) {
                                Text("so I")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(Color.gray.opacity(0.8))
                                
                                createActionText()
                                
                                Spacer()
                            }
                        }
                    } else {
                        // Even identity doesn't fit, wrap more aggressively
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("I am")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(Color.gray.opacity(0.8))
                                
                                Spacer()
                            }
                            
                            HStack(spacing: 8) {
                                createIdentityText()
                                
                                Spacer()
                            }
                            
                            HStack(spacing: 8) {
                                Text("so I")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(Color.gray.opacity(0.8))
                                
                                createActionText()
                                
                                Spacer()
                            }
                        }
                    }
                }
            }
        }
        .frame(height: calculateHeight())
    }
    
    // MARK: - Helper Views
    
    private func createIdentityText() -> some View {
        let text = displayIdentity
        let isPlaceholder = (mode == .identityOnly || mode == .interactive) && identity == "identity"
        let isTappable = (mode == .identityOnly || mode == .interactive) && onIdentityTap != nil
        
        return underlinedText(
            text,
            color: isPlaceholder ? .white : .white,
            isTappable: isTappable
        )
        .onTapGesture {
            if isTappable {
                onIdentityTap?()
            }
        }
    }
    
    private func createActionText() -> some View {
        let text = displayAction
        let isPlaceholder = (mode == .actionOnly || mode == .interactive) && action == "action"
        let isTappable = (mode == .actionOnly || mode == .interactive) && onActionTap != nil
        
        return underlinedText(
            text,
            color: isPlaceholder ? .white : .white,
            isTappable: isTappable
        )
        .onTapGesture {
            if isTappable {
                onActionTap?()
            }
        }
    }
    
    private func underlinedText(_ text: String, color: Color, isTappable: Bool) -> some View {
        Text(text)
            .font(.system(size: 30, weight: .semibold))
            .foregroundColor(color)
            .overlay(
                Rectangle()
                    .frame(height: 2)
                    .foregroundColor(color)
                    .offset(y: 4),
                alignment: .bottom
            )
            .opacity(isTappable ? 1.0 : 1.0) // Can adjust opacity for different states
    }
    
    // MARK: - Display Logic
    
    private var displayIdentity: String {
        switch mode {
        case .identityOnly, .interactive:
            return identity
        case .actionOnly, .readonly:
            return identity
        }
    }
    
    private var displayAction: String {
        switch mode {
        case .actionOnly, .interactive:
            return action
        case .identityOnly, .readonly:
            return action
        }
    }
    
    // MARK: - Layout Calculations
    
    private func estimatedWidth(for text: String) -> CGFloat {
        // More accurate text width estimation for 30pt semibold font
        let font = UIFont.systemFont(ofSize: 30, weight: .semibold)
        let attributes = [NSAttributedString.Key.font: font]
        let size = (text as NSString).size(withAttributes: attributes)
        return size.width + 20 // Add some padding for spacing
    }
    
    private func calculateHeight() -> CGFloat {
        // Base height for text + some padding
        return 120 // Enough for up to 3 lines of 30pt text
    }
}

// MARK: - Convenience Initializers

extension FlexibleSentenceView {
    /// Create a read-only sentence view (no taps)
    static func readonly(identity: String, action: String) -> FlexibleSentenceView {
        FlexibleSentenceView(
            identity: identity,
            action: action,
            mode: .readonly
        )
    }
    
    /// Create an identity selection view (only identity is tappable)
    static func identitySelection(action: String, onIdentityTap: @escaping () -> Void) -> FlexibleSentenceView {
        FlexibleSentenceView(
            identity: "identity",
            action: action,
            mode: .identityOnly,
            onIdentityTap: onIdentityTap
        )
    }
    
    /// Create an action selection view (only action is tappable)
    static func actionSelection(identity: String, onActionTap: @escaping () -> Void) -> FlexibleSentenceView {
        FlexibleSentenceView(
            identity: identity,
            action: "action",
            mode: .actionOnly,
            onActionTap: onActionTap
        )
    }
}

#Preview {
    VStack(spacing: 40) {
        // Interactive mode
        FlexibleSentenceView(
            identity: "a healthy person",
            action: "prepare a healthy meal",
            mode: .interactive,
            onIdentityTap: { print("Identity tapped") },
            onActionTap: { print("Action tapped") }
        )
        .padding()
        
        // Read-only mode
        FlexibleSentenceView.readonly(
            identity: "an extraordinary entrepreneur",
            action: "build revolutionary products"
        )
        .padding()
    }
    .background(Color.black)
} 
