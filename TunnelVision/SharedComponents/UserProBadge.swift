import SwiftUI

/// Small PRO badge shown next to premium users' names
struct UserProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color(red: 0.4, green: 0.8, blue: 0.7),  // Teal
                        Color(red: 0.5, green: 0.9, blue: 0.8)   // Light teal
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.3))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color(red: 0.4, green: 0.8, blue: 0.7),
                                Color(red: 0.5, green: 0.9, blue: 0.8)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 20) {
            // Standalone
            UserProBadge()
            
            // Next to name
            HStack(spacing: 6) {
                Text("John Doe")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                UserProBadge()
            }
            
            // Small context
            HStack(spacing: 4) {
                Text("@johndoe")
                    .font(.footnote)
                    .foregroundStyle(.gray)
                UserProBadge()
            }
        }
    }
}

