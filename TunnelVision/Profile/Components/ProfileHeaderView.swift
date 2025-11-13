import SwiftUI

struct ProfileHeaderView: View {
    let userId: String
    let displayName: String
    let username: String
    let avatarURL: String?
    var isNameLoaded: Bool = true

    var body: some View {
        HStack(spacing: 16) {
            AvatarView(userId: userId, fallbackURL: avatarURL, size: .l, border: .double(), accessibilityLabel: "profile-header")

            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if isNameLoaded {
                        Text(displayName.isEmpty ? username : displayName)
                            .font(.system(.title2, weight: .semibold))
                            .foregroundColor(.white)
                            .transition(.blurFadeCombined)
                    }
                }
                .animation(.easeInOut(duration: 0.24), value: isNameLoaded)

                HStack(spacing: 6) {
                    HStack(spacing: 2) {
                        Image(systemName: "laurel.leading").font(.system(size: 10)).foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                        Image(systemName: "trophy.fill").font(.system(size: 10)).foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                        Image(systemName: "laurel.trailing").font(.system(size: 10)).foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                    }
                    HStack(spacing: 2) {
                        Text("Top").font(.system(.caption, weight: .semibold)).foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                        Text("--%").font(.system(.caption, weight: .semibold)).foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray.opacity(0.25))
                }
            }
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea();
        ProfileHeaderView(userId: UUID().uuidString, displayName: "Pukha", username: "pukhadavid", avatarURL: nil, isNameLoaded: true)
            .padding()
    }.preferredColorScheme(.dark)
}

private extension AnyTransition {
    static var blurFadeCombined: AnyTransition {
        .modifier(
            active: BlurFadeModifier(opacity: 0, radius: 6, scale: 0.94),
            identity: BlurFadeModifier(opacity: 1, radius: 0, scale: 1)
        )
    }
}

private struct BlurFadeModifier: ViewModifier {
    let opacity: Double
    let radius: CGFloat
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale, anchor: .leading)
            .blur(radius: radius)
    }
}
