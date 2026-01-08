import SwiftUI

// MARK: - Paywall Social Proof View

struct PaywallSocialProofView: View {
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text("Join 100,000+ people")
                        .font(.title2) // Approx 22-24pt
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                
                Text("Real users turning goals into daily habits")
                    .font(.body)
                    .foregroundColor(Color.white.opacity(0.7))
            }
            .padding(.top, 40)
            
            // Reviews List
            VStack(spacing: 16) {
                ReviewCard(
                    avatarName: "Screenshot 2025-11-22 at 14.48.45",
                    name: "David",
                    handle: "@david",
                    stars: 5,
                    text: "Day 1 I wanted to quit so bad... now 90 days in, shipped 3 projects and coding doesn't feel like torture anymore. The streak thing lowkey works"
                )
                
                ReviewCard(
                    avatarName: "photo-1543610892-2b1f7e6d8ac4",
                    name: "Marco",
                    handle: "@marco",
                    stars: 5,
                    text: "Honestly 60 days and I'm up 15lbs of muscle. My boys and I compete on who's got the longest streak lol.  Makes gym time way less boring"
                )
            }
            .padding(.horizontal)
        }
        .padding(.bottom, 40)
    }
}

// MARK: - Review Card

private struct ReviewCard: View {
    let avatarName: String
    let name: String
    let handle: String
    let stars: Int
    let text: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: Avatar + Info + Stars
            HStack(alignment: .top) {
                // Avatar & Info
                HStack(spacing: 12) {
                    // Avatar Placeholder
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Image(avatarName)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 48, height: 48)
                                .clipShape(Circle())
                        )
                    
                    // Name/Handle
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text(handle)
                            .font(.subheadline)
                            .foregroundColor(Color.white.opacity(0.7))
                    }
                }
                
                Spacer()
                
                // Stars
                HStack(spacing: 2) {
                    ForEach(0..<5) { index in
                        Image(systemName: index < stars ? "star.fill" : "star")
                            .foregroundColor(.yellow)
                            .font(.system(size: 14))
                    }
                }
            }
            
            // Review Text
            Text(text)
                .font(.body)
                .lineSpacing(4)
                .foregroundColor(.white)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(white: 0.12)) // Dark gray card bg
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}

// MARK: - Preview

struct PaywallSocialProofView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            PaywallSocialProofView()
        }
    }
}
