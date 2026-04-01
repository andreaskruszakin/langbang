import SwiftUI

/// Sheet view displaying free plan status and premium upgrade options.
struct FreePlanSheetView: View {
    let memberSinceDate: Date
    let onTryForFree: () -> Void
    
    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            contentLayout
        } else {
            contentLayout
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(legacySheetBackground.ignoresSafeArea())
        }
    }
    
    private var contentLayout: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            headerSection
            
            // Feature list
            featureList
            
            Spacer()
            
            // Footer
            footerSection
            
            // CTA Button
            ctaButton
        }
        .padding(.horizontal, 24)
        .padding(.top, 48)
        .padding(.bottom, 24)
    }
    
    private var legacySheetBackground: some View {
        LinearGradient(
            colors: [
                Color(red: 0.08, green: 0.09, blue: 0.12),
                .black
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(Color.black.opacity(0.84))
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("You're on a Free Plan")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
            
            HStack(spacing: 4) {
                Text("Upgrade to enter flow with")
                    .foregroundStyle(.white)
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.white)
                    .font(.callout.weight(.semibold))
                Text("Premium")
                    .foregroundStyle(.white)
                    .font(.callout.weight(.semibold))
            }
            .font(.callout)
        }
    }
    
    // MARK: - Feature List
    
    private var featureList: some View {
        VStack(alignment: .leading, spacing: 20) {
            FreePlanFeatureRow(title: "Unlimited Habits & Visions")
            
            FreePlanFeatureRow(
                title: "Scheduled Focus Blocks",
                description: "Automated Deep Work Blocks that Get you in the Zone"
            )
            
            FreePlanFeatureRow(title: "Premium Badge on Profile")
            
            FreePlanFeatureRow(
                title: "Medium & Large Widgets"
            )

            FreePlanFeatureRow(
                title: "Habit Analytics"
            )
        }
    }
    
    // MARK: - Footer
    
    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Thank you for joining our mission to help people move from noise to focus to flow.")
                .font(.subheadline)
                .foregroundStyle(.gray)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, 40)
            
            HStack(spacing: 4) {
                Text("❤️")
                Text("Member since \(formattedDate)")
                    .foregroundStyle(.gray)
            }
            .font(.subheadline)
        }
    }
    
    private var formattedDate: String {
        memberSinceDate.formatted(.dateTime.month(.wide).day().year())
    }
    
    // MARK: - CTA Button
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onTryForFree) {
                Text("Try for Free")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
            }
            .buttonStyle(.glassProminent)
            .tint(LinearGradient(
                colors: [
                    .blue,
                    Color(red: 0.6, green: 0.9, blue: 0.85)
                ],
                startPoint: .leading,
                endPoint: .trailing
            ))
            .foregroundStyle(.white)
        } else {
            Button(action: onTryForFree) {
                Text("Try for Free")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .background(
                LinearGradient(
                    colors: [
                        .blue,
                        Color(red: 0.6, green: 0.9, blue: 0.85)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

// MARK: - Feature Row

private struct FreePlanFeatureRow: View {
    let title: String
    var description: String? = nil
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark")
                .font(.body.weight(.bold))
                .foregroundStyle(.white.opacity(0.7))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                
                if let description {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    FreePlanSheetView(
        memberSinceDate: Date.now,
        onTryForFree: {}
    )
    .preferredColorScheme(.dark)
}
