import SwiftUI

/// Standardized row for displaying a user (Avatar + Name + Username/Subtitle).
/// Used in Friends List, Friend Requests, Leaderboards, etc.
public struct UserRow: View {
    public let userId: String?
    public let displayName: String
    public let username: String
    public let avatarURL: String?
    public var isPremium: Bool = false
    public var subtitle: String? = nil
    public var showBackground: Bool = true
    
    // Custom views
    public var accessory: AnyView?
    public var customLeading: AnyView?
    
    public init(
        userId: String? = nil,
        displayName: String,
        username: String,
        avatarURL: String? = nil,
        isPremium: Bool = false,
        subtitle: String? = nil,
        showBackground: Bool = true,
        accessory: AnyView? = nil,
        customLeading: AnyView? = nil
    ) {
        self.userId = userId
        self.displayName = displayName
        self.username = username
        self.avatarURL = avatarURL
        self.isPremium = isPremium
        self.subtitle = subtitle
        self.showBackground = showBackground
        self.accessory = accessory
        self.customLeading = customLeading
    }
    
    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                if let customLeading {
                    customLeading
                } else if let userId = userId {
                    AvatarView(
                        userId: userId,
                        fallbackURL: avatarURL,
                        size: .s,
                        border: .double(),
                        accessibilityLabel: displayName
                    )
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(displayName)
                            .font(.body.weight(.regular))
                            .foregroundStyle(.primary)
                        
                        if isPremium {
                            UserProBadge()
                        }
                    }
                    
                    Text(subtitle ?? username)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }
            }
            .padding(.vertical, 1)

            Spacer(minLength: 0)

            if let accessory {
                accessory
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            showBackground ? RowTokens.backgroundLight : Color.clear,
            in: RoundedRectangle(cornerRadius: RowTokens.cornerRadius, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: RowTokens.cornerRadius, style: .continuous))
    }
}

// MARK: - Previews

#Preview("User Row Variants") {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            UserRow(
                userId: "1",
                displayName: "Adam",
                username: "adam",
                isPremium: true
            )
            
            UserRow(
                userId: "2",
                displayName: "Jane Doe",
                username: "jane",
                subtitle: "In your contacts",
                accessory: AnyView(
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.gray)
                )
            )
            
            UserRow(
                userId: "3",
                displayName: "Lisa Simpson",
                username: "lisa",
                accessory: AnyView(
                    HStack(spacing: 12) {
                        Image(systemName: "xmark").foregroundStyle(.gray)
                        Image(systemName: "checkmark").foregroundStyle(.blue)
                    }
                )
            )
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
