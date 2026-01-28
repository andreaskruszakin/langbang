import SwiftUI

/// A centered header component with an optional app title, a prominent headline, and a subtitle.
/// Replaces feature-specific AuthHeader.
public struct CenteredHeader: View {
    public var showAppTitle: Bool = true
    public let headline: String
    public var subtitle: String? = nil
    
    public init(
        showAppTitle: Bool = true,
        headline: String,
        subtitle: String? = nil
    ) {
        self.showAppTitle = showAppTitle
        self.headline = headline
        self.subtitle = subtitle
    }
    
    public var body: some View {
        VStack(spacing: 40) {
            if showAppTitle {
                Text("TUNNELVISION")
                    .font(.system(.title2, weight: .semibold))
                    .foregroundStyle(.primary)
            }
            
            VStack(spacing: 16) {
                Text(headline)
                    .font(.system(.title, weight: .semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                
                if let subtitle {
                    Text(subtitle)
                        .font(DSTypography.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 40) {
            CenteredHeader(
                headline: "Let's create your account",
                subtitle: "Join visionaries who make habits milestones"
            )
            
            CenteredHeader(
                showAppTitle: false,
                headline: "Welcome Back"
            )
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
