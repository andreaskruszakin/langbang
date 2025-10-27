import SwiftUI

struct ProfileHeaderView: View {
    let displayName: String
    let username: String
    let avatarURL: String?
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(Color.white.opacity(0.05))
                CachedAsyncImage(url: avatarURL ?? "", transform: .init(width: 160, quality: 80, resize: "cover")) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView()
                }
            }
            .frame(width: 75, height: 75)
            .clipShape(Circle())
            .overlay { ZStack { Circle().stroke(.white, lineWidth: 2); Circle().stroke(.black) } }

            VStack(alignment: .leading, spacing: 6) {
                Text(displayName)
                    .font(.system(.title2, weight: .semibold))
                    .foregroundColor(.white)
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
        ProfileHeaderView(displayName: "Pukha", username: "pukhadavid", avatarURL: nil)
            .padding()
    }.preferredColorScheme(.dark)
}
