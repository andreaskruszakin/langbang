import SwiftUI

struct GreetingCardView: View {
    // Removed userName; static copy for now
    
    // Action callback for the button
    var onCreateTunnelvision: () -> Void = {}
    
    var body: some View {
        ZStack {
            VStack(spacing: 12) {
                // Greeting Text
                Text("Ooo, it’s quiet… too quiet. Let’s build.")
                    .font(.system(.title3, weight: .semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                
                // Subtitle
                VStack(spacing: 0) {
                    Text("It's time to build your habits.")
                        .font(.system(.callout))
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                    
                    Text("Pick your first goal make it real.")
                        .font(.system(.callout))
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                
                // Create Button
                if #available(iOS 26.0, *) {
                    Button(action: onCreateTunnelvision) {
                        Text("Create your first habit")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 16.0)
                            .padding(.vertical, 8.0)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.white)
                    .padding(.top, 8)
                } else {
                    Button(action: onCreateTunnelvision) {
                        Text("Create your first habit")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 24.0)
                            .padding(.vertical, 12.0)
                            .background(Color.white)
                            .cornerRadius(12)
                    }
                    .padding(.top, 12)
                }
            }
            .padding(.horizontal)
        }
        .padding(.horizontal)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        GreetingCardView()
    }
}
