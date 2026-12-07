import SwiftUI
#if canImport(RiveRuntime)
import RiveRuntime
#endif

struct MockLeaderboardListView: View {
    @State private var animatedRows: Int = 0
    
    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                MockLeaderboardRow(
                    rank: 1,
                    username: "Marco",
                    streak: 42,
                    avatarImageName: "photo-1543610892-2b1f7e6d8ac4",
                    isCurrentUser: false
                )
                .opacity(animatedRows >= 1 ? 1 : 0)
                .scaleEffect(animatedRows >= 1 ? 1 : 0.95)
                .offset(y: animatedRows >= 1 ? 0 : 10)
                
                MockLeaderboardRow(
                    rank: 2,
                    username: "David",
                    streak: 38,
                    avatarImageName: "Screenshot 2025-11-22 at 14.48.45",
                    isCurrentUser: true
                )
                .opacity(animatedRows >= 2 ? 1 : 0)
                .scaleEffect(animatedRows >= 2 ? 1 : 0.95)
                .offset(y: animatedRows >= 2 ? 0 : 10)
                
                MockLeaderboardRow(
                    rank: 3,
                    username: "Mike",
                    streak: 31,
                    avatarImageName: "photo-1543610892-0b1f7e6d8ac1",
                    isCurrentUser: false
                )
                .opacity(animatedRows >= 3 ? 1 : 0)
                .scaleEffect(animatedRows >= 3 ? 1 : 0.95)
                .offset(y: animatedRows >= 3 ? 0 : 10)
                
                MockLeaderboardRow(
                    rank: 4,
                    username: "Jessica",
                    streak: 25,
                    avatarImageName: "balablabla",
                    isCurrentUser: false
                )
                .opacity(animatedRows >= 4 ? 1 : 0)
                .scaleEffect(animatedRows >= 4 ? 1 : 0.95)
                .offset(y: animatedRows >= 4 ? 0 : 10)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            
            // Bottom black gradient to make rows fade out
            LinearGradient(
                colors: [.black.opacity(0), .black.opacity(0.8), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .allowsHitTesting(false)
        }
        .onAppear {
            animateRows()
        }
    }
    
    private func animateRows() {
        for i in 1...4 {
            let delay = Double(i) * 0.12
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    animatedRows = i
                }
            }
        }
    }
}

// MARK: - Mock Leaderboard Row
struct MockLeaderboardRow: View {
    let rank: Int
    let username: String
    let streak: Int
    let avatarImageName: String?
    let isCurrentUser: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            // Rank
            Group {
                if rank == 1 { seal(color: .yellow, textColor: Color(red: 0.56, green: 0.27, blue: 0)) }
                else if rank == 2 { seal(color: Color(white: 0.85), textColor: Color(white: 0.35)) }
                else if rank == 3 { seal(color: Color.orange, textColor: Color(red: 0.43, green: 0, blue: 0)) }
                else {
                    Text("\(rank)")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                }
            }
            
            // Avatar
            ZStack {
                if let imageName = avatarImageName {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.2))
                }
            }
            .frame(width: 30, height: 30)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 1))
            
            // Username
            Text(isCurrentUser ? "You" : username)
                .fontWeight(.medium)
                .foregroundStyle(.white)
            
            Spacer()
            
            // Streak
            HStack(spacing: 6) {
                FlameIconView()
                    .frame(width: 16, height: 16)
                
                Text("\(streak)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.74, blue: 0.2),
                                Color(red: 1.0, green: 0.91, blue: 0.44)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .padding(.vertical, 16)
        .background {
            if isCurrentUser {
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color.white.opacity(0), location: 0.0),
                        .init(color: Color.white.opacity(0.06), location: 0.5),
                        .init(color: Color.white.opacity(0), location: 1.0)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
    }
    
    // Seal helper from RankBadgeView
    private func seal(color: Color, textColor: Color) -> some View {
        ZStack {
            Image(systemName: "seal.fill").foregroundStyle(color)
            Image(systemName: "seal").fontWeight(.regular).foregroundStyle(Color.black.opacity(0.2))
            Text("\(rank)")
                .font(.system(size: 10))
                .fontWeight(.heavy)
                .foregroundStyle(textColor)
                .padding(.top, 1)
        }
        .frame(width: 22, height: 22)
    }
}

#if canImport(RiveRuntime)
/// Displays a paused Rive flame if RiveRuntime is available; used for streaks.
private struct FlameIconView: View {
    @StateObject private var rive = RiveViewModel(fileName: "flame_animationff")
    var body: some View {
        rive.view()
            .onAppear { rive.stop() } // keep first frame (no animation)
    }
}
#else
/// Safe fallback if RiveRuntime isn't available or asset is missing.
private struct FlameIconView: View {
    var body: some View {
        Image(systemName: "flame.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.yellow)
    }
}
#endif

#Preview {
    ZStack {
        AppBackground()
        MockLeaderboardListView()
    }
}
