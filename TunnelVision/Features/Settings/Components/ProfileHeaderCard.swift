import SwiftUI
import PhotosUI

// MARK: - Profile Header Card
struct ProfileHeaderCard: View {
    let userId: String
    let username: String
    let email: String
    let avatarURL: String?

    // Actions
    let onPickPhoto: () -> Void
    let onEditUsername: () -> Void

    var body: some View {
        SettingsSection(title: "ACCOUNT") {
            VStack(spacing: 0) {
                PhotosPicker(selection: .constant(nil)) { EmptyView() }
                    .labelsHidden()
                    .frame(width: 0, height: 0)
                    .opacity(0)
                    .accessibilityHidden(true)

                Button(action: onPickPhoto) {
                    HStack {
                        AvatarView(userId: userId, fallbackURL: avatarURL, size: .sm, border: .single(), accessibilityLabel: "settings-profile-photo")
                            .frame(width: 36, height: 36)
                            .padding(.trailing, 4)
                        Text("Profile Photo")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.gray)
                    }
                    .padding(.vertical, 16)
                    .padding(.horizontal, 20)
                }

                Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 20)

                SettingsRow(icon: "app.badge.fill", title: "Username", value: username, action: onEditUsername)

                Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 20)

                HStack {
                    Image(systemName: "envelope.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.white)
                        .frame(width: 36)
                    Text("Email").font(.system(size: 18)).foregroundStyle(.white)
                    Spacer()
                    Text(email)
                        .foregroundStyle(.gray)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.right").foregroundStyle(.gray).opacity(0.5)
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 20)
            }
            .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
            .cornerRadius(16)
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        ProfileHeaderCard(
            userId: UUID().uuidString,
            username: "john",
            email: "john@apple.com",
            avatarURL: nil,
            onPickPhoto: {}, onEditUsername: {}
        ).padding()
    }.preferredColorScheme(.dark)
}


