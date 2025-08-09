import SwiftUI

struct GreetingCardView: View {
    // Mock user name - this would come from a user model in a real app
    var userName: String = "DAVID"
    
    // Action callback for the button
    var onCreateTunnelvision: () -> Void = {}
    
    var body: some View {
        ZStack {
            // Greeting Background
            Image("GreetingBackground")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(height: 529)
                .clipShape(RoundedRectangle(cornerRadius: 24))
            
            VStack(spacing: 8) {
                // Greeting Text
                Text("HEYYYYY \(userName)")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                
                // Subtitle
                VStack(spacing: 0) {
                    Text("It's time to build your vision.")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    
                    Text("Pick your first goal make it real.")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                }
                
                // Create Button
                Button(action: onCreateTunnelvision) {
                    Text("Create your first Tunnelvision")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(16)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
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
