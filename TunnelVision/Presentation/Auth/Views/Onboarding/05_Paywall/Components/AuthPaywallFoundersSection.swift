import SwiftUI

// MARK: - Founders Section

struct AuthPaywallFoundersSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Who’s behind Tunnelvision?")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)

            Image("founders_feedback_street")
                .resizable()
                .scaledToFill()
                .frame(width: 180, height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .stroke(Color.white.opacity(0.9), lineWidth: 3)
                }
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 18) {
                (
                    Text("Hi! We’re ").foregroundStyle(.white)
                    + Text("David and Marco, the creators of Tunnelvision").foregroundStyle(.white).bold()
                    + Text(".").foregroundStyle(.white)
                )
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

                Text("We built this app because we were tired of losing hours to apps we didn’t even enjoy opening. So we made the one we wished existed.")
                    .font(.body)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                (
                    Text("We’re 100% independent and self-financed. ").foregroundStyle(.white)
                    + Text("We make money through subscriptions, not your data!").foregroundStyle(.white).bold()
                )
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

                Text("Tunnelvision Plus is how we keep building it. If you like what we’re building, picking up a Plus plan means a lot.")
                    .font(.body)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Thank you for your support!")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.24, green: 0.45, blue: 0.94))
    }
}
