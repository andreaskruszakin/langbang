import SwiftUI

// MARK: - Legal Section

struct AuthPaywallLegalSection: View {
    let legalDescription: String
    let termsURL: URL
    let privacyURL: URL

    var body: some View {
        VStack(spacing: 28) {
            HStack(spacing: 40) {
                Link(destination: termsURL) {
                    Label {
                        Text("Terms of use")
                    } icon: {
                        Image(systemName: "scroll.fill")
                    }
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                }

                Link(destination: privacyURL) {
                    Label {
                        Text("Privacy policy")
                    } icon: {
                        Image(systemName: "hand.raised.fill")
                    }
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)

            Text(legalDescription)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.35))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 8)
        .padding(.bottom, 24)
    }

}
