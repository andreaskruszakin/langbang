import SwiftUI

/// Horizontal divider with centered "or" text.
struct AuthDivider: View {
    var text: String = "or"
    
    var body: some View {
        HStack(spacing: 12) {
            dividerLine
            
            Text(text)
                .font(AuthStyles.bodyFont)
                .foregroundStyle(.white)
            
            dividerLine
        }
    }
    
    private var dividerLine: some View {
        Rectangle()
            .fill(AuthStyles.placeholderColor)
            .frame(height: 1)
    }
}

#Preview {
    VStack(spacing: 24) {
        AuthDivider()
        AuthDivider(text: "or continue with")
    }
    .padding()
    .authBackground()
}

