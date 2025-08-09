import SwiftUI
import UserNotifications

struct NotificationPermissionView: View {
    @State private var showHomeScreen = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // App title
                Text("TUNNELVISION")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.top, 50)
                
                Spacer()
                
                // Bell icon
                Image(systemName: "bell.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 80, height: 80)
                    .foregroundColor(.white)
                    .padding(.bottom, 40)
                
                // Main headline
                Text("Turn on reminders. Stay on track.")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                
                // Subtext
                Text("Get reminded to stay on track, check in, and back your crew.")
                    .font(.body)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
                
                Spacer()
                
                // Enable notifications button
                Button(action: {
                    requestNotificationPermission()
                }) {
                    Text("Turn on notifications")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.white)
                        )
                        .padding(.horizontal, 28)
                        .padding(.bottom, 20)
                }
            }
            .padding(.bottom, 20)
        }
        .fullScreenCover(isPresented: $showHomeScreen) {
            // Navigate to Home Screen
            HomeView()
        }
    }
    
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            DispatchQueue.main.async {
                // Regardless of whether permission was granted, move to the next screen
                // In a real app, you might want to handle this differently
                self.showHomeScreen = true
            }
        }
    }
}

struct NotificationPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        NotificationPermissionView()
    }
}
