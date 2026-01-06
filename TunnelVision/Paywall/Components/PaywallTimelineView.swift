import SwiftUI

// MARK: - Paywall Timeline View

struct PaywallTimelineView: View {
    let context: PaywallContext
    
    init(context: PaywallContext = .generic) {
        self.context = context
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 0) {
            // Context-aware headline
            Text(context.headline)
                .font(.title2)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
                .foregroundColor(.white)
                .padding(.top, 16)
                .padding(.bottom, 8)
            
            // Context-aware subtitle
            Text(context.subtitle)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
                .padding(.horizontal, 32)
                .padding(.bottom, 24)

            // Timeline with continuous line
            HStack(alignment: .top, spacing: 20) {
                // Left column: Icons with continuous line behind
                ZStack(alignment: .top) {
                    // Background lines
                    VStack(spacing: 0) {
                        // White/light line for first two items
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white, Color.white.opacity(0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 4)
                            .frame(height: 180) // Height for first two items
                        
                        // Dark gray line for remaining items
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(width: 4)
                            .frame(height: 106)
                    }
                    .padding(.top, 24) // Start from center of first icon
                    
                    // Icons column
                    VStack(spacing: 0) {
                        // Checkmark - completed (white bg)
                        TimelineIcon(
                            icon: "checkmark",
                            iconColor: .black,
                            iconBgColor: .white,
                            iconSize: 48,
                            iconFontSize: 20
                        )
                        .frame(height: 90)
                        
                        // Lock - unlocked/current (white bg with stroke)
                        TimelineIcon(
                            icon: "lock.open.fill",
                            iconColor: .black,
                            iconBgColor: .white,
                            iconSize: 48,
                            iconFontSize: 18
                        )
                        .frame(height: 90)
                        
                        // Bell - future (dark bg)
                        TimelineIcon(
                            icon: "bell.fill",
                            iconColor: .white,
                            iconBgColor: Color(white: 0.15),
                            iconSize: 48,
                            iconFontSize: 18
                        )
                        .frame(height: 90)
                        
                        // Star - future (dark bg)
                        TimelineIcon(
                            icon: "star.fill",
                            iconColor: .white,
                            iconBgColor: Color(white: 0.15),
                            iconSize: 48,
                            iconFontSize: 18
                        )
                        .frame(height: 80)
                    }
                }
                .frame(width: 48)
                
                // Right column: Text content
                VStack(alignment: .leading, spacing: 0) {
                    TimelineText(title: "You've started", subtitle: "Your streak begins now.")
                        .frame(height: 90, alignment: .top)
                    TimelineText(title: "Today: First win", subtitle: "Habit completed, apps blocked. Invite friends to build together.")
                        .frame(height: 90, alignment: .top)
                    TimelineText(title: "Day 6: See first results", subtitle: "Track how your consistency shifts, and how your days open up.")
                        .frame(height: 90, alignment: .top)
                    TimelineText(title: "Day 7: Take your next steps", subtitle: "97% who reach day 7 build a 30 day streak.")
                        .frame(height: 80, alignment: .top)
                }
            }
        }
        .padding(.horizontal)
    }
}

// MARK: - Timeline Icon

private struct TimelineIcon: View {
    let icon: String
    let iconColor: Color
    let iconBgColor: Color
    let iconSize: CGFloat
    let iconFontSize: CGFloat
    
    var body: some View {
        VStack {
            ZStack {
                Circle()
                    .fill(iconBgColor)
                    .frame(width: iconSize, height: iconSize)
                
                Image(systemName: icon)
                    .font(.system(size: iconFontSize, weight: .bold))
                    .foregroundColor(iconColor)
            }
            Spacer()
        }
    }
}

// MARK: - Timeline Text

private struct TimelineText: View {
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            
            Text(subtitle)
                .font(.system(size: 15))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
    }
}

// MARK: - Preview

struct PaywallTimelineView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                PaywallTimelineView(context: .habitLimit)
            }
            .previewDisplayName("Habit Limit")
            
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                PaywallTimelineView(context: .scheduleAppBlocking)
            }
            .previewDisplayName("Schedule App Blocking")
            
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)
                PaywallTimelineView(context: .generic)
            }
            .previewDisplayName("Generic")
        }
    }
}

