import SwiftUI
import UserNotifications
import UIKit

/// Final onboarding step: Request notification permission.
struct NotificationPermissionView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var animateNotification: Bool = false
    
    var body: some View {
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                // Top Bar with Skip
                HStack {
                    Spacer()
                    Button {
                        authManager.proceed(to: .profileFriends)
                    } label: {
                        Text("Skip")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                }
                
                Spacer()
                
                // Abstract Card Visual
                ZStack {
                    // Card Background
                    RoundedRectangle(cornerRadius: 48, style: .continuous)
                        .fill(Color(white: 0.15))
                        .frame(maxWidth: .infinity) // Full width
                        .frame(height: 500) // Taller to match scale
                    
                    // Dynamic Island
                    Capsule()
                        .fill(Color.black)
                        .frame(width: 100, height: 32)
                        .offset(y: -215)
                    
                    // Clock
                    Text("9:41")
                        .font(.system(size: 86, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.5))
                        .offset(y: -115)
                    
                    // Notification Banner
                    notificationBanner
                        .opacity(animateNotification ? 1 : 0)
                        .scaleEffect(animateNotification ? 1 : 0.9)
                        .offset(y: animateNotification ? 0 : 20)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: animateNotification)
                    
                    // Bottom Gradient Mask
                    VStack {
                        Spacer()
                        LinearGradient(
                            colors: [.clear, .black.opacity(1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 350)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
                }
                .padding(.horizontal, 16) // 16px distance from edges
                // Add subtle glow/shadow behind
                .shadow(color: .white.opacity(0.05), radius: 40, x: 0, y: 0)
                
                Spacer()
                
                // Bottom Content
                VStack(spacing: 32) {
                    VStack(spacing: 12) {
                        Text("Don't break your streak")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                        
                        Text("Daily nudges to keep your streak alive and growing.")
                            .font(.body)
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                    }
                    
                    PrimaryButton(
                        title: "Enable Notifications",
                        action: requestNotificationPermission
                    )
                    .padding(.horizontal, 24)
                }
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            // Delay slightly to let the view settle, then animate in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                animateNotification = true
            }
        }
    }
    
    private var notificationBanner: some View {
        HStack(alignment: .center, spacing: 12) {
            // App Icon
            Image("Icon-iOS-Default-1024x1024")
                .resizable()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("Time for Meditate")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    
                    Spacer()
                    
                    Text("now")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                }
                
                Text("Notification")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .modifier(NotificationGlassModifier()) // Apply glass to the banner shape
        .padding(.horizontal, 12) // Margin from the mock iPhone edge (middle of 8-16)
    }
    
    struct NotificationGlassModifier: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 26.0, *) {
                content.glassEffect(.regular, in: .rect(cornerRadius: 22))
            } else {
                content.background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                        )
                )
            }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async {
                // ✅ Register for remote push notifications if granted
                if granted {
                    UIApplication.shared.registerForRemoteNotifications()
                }
                authManager.proceed(to: .profileFriends)
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return NotificationPermissionView()
        .withAppDependencies(deps)
}
