import SwiftUI

struct FriendInviteView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @StateObject private var profileRouter = ProfileRoutingManager() // Helper for LeaderboardRowView
    @State private var animatedRows: Int = 0
    
    var body: some View {
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                // Top Bar with Skip
                HStack {
                    Spacer()
                    Button {
                        // Skip friends flow but continue to vision selection
                        authManager.proceed(to: .profileGravity)
                    } label: {
                        Text("Skip")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                }
                
                Spacer().frame(height: 40)
                
                // Header
                VStack(spacing: 8) {
                    Text("Friends make you 3.2x more consistent")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    
                    Text("Connect with friends to get started!")
                        .font(.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                
                Spacer().frame(height: 40)
                
                // Avatars Mock (Bubbles)
                HStack(spacing: -20) {
                    avatar(name: "memoji2")
                    avatar(name: "memoji0", size: 90)
                        .offset(y: -10)
                        .zIndex(1)
                    avatar(name: "memoji1")
                }
                .padding(.bottom, 40)
                
                // Leaderboard List
                VStack(spacing: 0) {
                    ForEach(Array(mockEntries.enumerated()), id: \.element.id) { index, entry in
                        LeaderboardRowView(
                            entry: entry,
                            metric: .habitsDone,
                            isCurrentUser: false,
                            isLocked: true, // Blur everyone in mock
                            verticalPadding: 10
                        )
                        .environmentObject(profileRouter)
                        .padding(.horizontal, 16)
                        .opacity(animatedRows >= index + 1 ? 1 : 0)
                        .scaleEffect(animatedRows >= index + 1 ? 1 : 0.95)
                        .offset(y: animatedRows >= index + 1 ? 0 : 10)
                    }
                    .padding(.vertical, 8)
                }
                // Card Background
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(white: 0.1))
                )
                .padding(.horizontal, 16)
                
                Spacer()
                
                // Bottom Button
                PrimaryButton(
                    title: "See Friends on Tunnelvision",
                    systemImage: "person.crop.circle.badge.plus",
                    action: {
                        authManager.proceed(to: .addFriends)
                    }
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            animateRows()
        }
    }
    
    private func avatar(name: String, size: CGFloat = 74) -> some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.15))
            
            Image(name)
                .resizable()
                .scaledToFill()
                .clipShape(Circle())
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
    }
    
    private func animateRows() {
        for i in 1...mockEntries.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    animatedRows = i
                }
            }
        }
    }
    
    // Mock Data adapted to LeaderboardEntry
    private let mockEntries: [LeaderboardEntry] = [
        LeaderboardEntry(username: "Sarah", avatarURL: URL(string: "https://picsum.photos/seed/sarah/200"), streaks: 0, habitsDone: 12, rank: 1),
        LeaderboardEntry(username: "David", avatarURL: URL(string: "https://picsum.photos/seed/david/200"), streaks: 0, habitsDone: 8, rank: 2),
        LeaderboardEntry(username: "Marco", avatarURL: URL(string: "https://picsum.photos/seed/marco/200"), streaks: 0, habitsDone: 6, rank: 3),
        LeaderboardEntry(username: "Kenji", avatarURL: URL(string: "https://picsum.photos/seed/kenji/200"), streaks: 0, habitsDone: 4, rank: 4),
        LeaderboardEntry(username: "Amir", avatarURL: URL(string: "https://picsum.photos/seed/amir/200"), streaks: 0, habitsDone: 3, rank: 5)
    ]
}

#Preview {
    let deps = AppDependencies()
    return FriendInviteView()
        .withAppDependencies(deps)
}
