import SwiftUI

/// Final onboarding step: Request notification permission.
struct AuthNotificationView: View {
    @Environment(AuthFlowManager.self) private var authManager
    private let factory: PresentationDependencyFactory
    @State private var animateNotification: Bool = false
    
    init(factory: PresentationDependencyFactory) {
        self.factory = factory
    }
    
    var body: some View {
        ZStack {
            FluidAuroraBackground()
            
            VStack(spacing: 0) {
                Spacer()
                
                // Abstract Card Visual
                ZStack {
                    // Card Background
                    RoundedRectangle(cornerRadius: 48, style: .continuous)
                        .fill(Color(white: 0.15))
                        .frame(maxWidth: .infinity) // Full width
                    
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
                }
                .frame(height: 500) // Taller to match scale
                .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
                // Real alpha mask: smoothly fades card content near the bottom instead of overlaying black.
                .mask(
                    RoundedRectangle(cornerRadius: 48, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: 0.4),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .padding(.horizontal, 16) // 16px distance from edges
                // Add subtle glow/shadow behind
                .shadow(color: .white.opacity(0.05), radius: 40, x: 0, y: 0)
                
                Spacer()
                
                // Bottom Content
                VStack(spacing: 32) {
                    VStack(spacing: 12) {
                        Text("Notifications make you 3.2x more consistent")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                        
                        Text("We use notifications to support your habits when they tend to work best, based on your own patterns.")
                            .font(.body)
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                    }
                    
                    // Group the buttons with tighter spacing
                    VStack(spacing: 12) {
                        ActionButton(
                            title: "Enable Notifications",
                            action: requestNotificationPermission
                        )
                        .padding(.horizontal, 24)

                        ActionButton(title: "Not Now", style: .tertiary) {
                            authManager.skipOnboardingStep()
                        }
                    }
                }
                .padding(.bottom, 12)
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
        Task { @MainActor in
            let granted = await factory.system.notificationAuthorizationService.requestAuthorization(options: [.alert, .sound, .badge])
            if granted {
                factory.system.remoteNotificationRegistrar.registerForRemoteNotifications()
            }
            authManager.continueOnboarding()
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    AuthNotificationView(factory: factory)
        .withAppContainer(factory)
}
