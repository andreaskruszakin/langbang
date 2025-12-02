import SwiftUI

/// Reusable header component with app title, headline, and subtitle.
struct AuthHeader: View {
    var showAppTitle: Bool = true
    let headline: String
    var subtitle: String? = nil
    
    var body: some View {
        VStack(spacing: 40) {
            if showAppTitle {
                Text("TUNNELVISION")
                    .font(AuthStyles.titleFont)
                    .foregroundStyle(.primary)
            }
            
            VStack(spacing: 16) {
                Text(headline)
                    .font(AuthStyles.headlineFont)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                
                if let subtitle {
                    Text(subtitle)
                        .font(AuthStyles.bodyFont)
                        .foregroundStyle(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        AuthHeader(
            headline: "Let's create your account",
            subtitle: "Join visionaries who make habits milestones"
        )
        
        AuthHeader(
            showAppTitle: false,
            headline: "Welcome Back"
        )
    }
    .padding()
    .authBackground()
}

