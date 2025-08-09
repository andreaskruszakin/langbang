import SwiftUI

struct TodaysVisionCard: View {
    let vision: VisionModel
    let todaysPost: SupabaseManager.PostModel?
    let onTap: () -> Void
    
    // Carousel effect properties
    var scale: CGFloat = 1.0
    var opacity: Double = 1.0
    var blur: CGFloat = 0.0
    var showText: Bool = true
    
    @State private var recentImage: UIImage?
    @State private var isLoadingImage = false
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        VStack(spacing: showText ? DesignSystem.Spacing.xl : 0) {
            // Story-style card
        Button(action: onTap) {
            ZStack {
                    // Background with rounded corners
                    RoundedRectangle(cornerRadius: DesignSystem.Dimensions.visionCardCornerRadius)
                        .fill(DesignSystem.Colors.cardBackground)
                        .frame(
                            width: DesignSystem.Dimensions.visionCardWidth,
                            height: DesignSystem.Dimensions.visionCardHeight
                        )
                    
                    if let recentImage = recentImage {
                        // Recent photo as background
                        Image(uiImage: recentImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(
                                width: DesignSystem.Dimensions.visionCardWidth,
                                height: DesignSystem.Dimensions.visionCardHeight
                            )
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Dimensions.visionCardCornerRadius))
                    .overlay(
                                // Gradient overlay for better text readability
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        DesignSystem.Colors.overlay,
                                        Color.clear,
                                        DesignSystem.Colors.overlay
                                    ]),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Dimensions.visionCardCornerRadius))
                    )
                
                        // Completion indicator or plus overlay
                        if todaysPost != nil {
                            // Small checkmark for completed
                            VStack {
                                HStack {
                                    Spacer()
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(DesignSystem.Colors.success)
                                        .background(DesignSystem.Colors.primary.clipShape(Circle()))
                                        .padding(.top, DesignSystem.Spacing.xs)
                                        .padding(.trailing, DesignSystem.Spacing.xs)
                                }
                                Spacer()
                            }
                        } else {
                            // Plus icon for incomplete
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(DesignSystem.Colors.primary)
                        }
                        
                    } else {
                        // Placeholder with plus when no recent photo
                        ZStack {
                            RoundedRectangle(cornerRadius: DesignSystem.Dimensions.visionCardCornerRadius)
                                .fill(DesignSystem.Colors.placeholderBackground.opacity(0.4))
                                .frame(
                                    width: DesignSystem.Dimensions.visionCardWidth,
                                    height: DesignSystem.Dimensions.visionCardHeight
                                )
                            
                            if isLoadingImage {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: DesignSystem.Colors.primary))
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundColor(DesignSystem.Colors.primary)
                            }
                        }
                    }
                    
                    // Border for story-like appearance
                    RoundedRectangle(cornerRadius: DesignSystem.Dimensions.visionCardCornerRadius)
                        .stroke(
                            todaysPost != nil ? DesignSystem.Colors.success.opacity(0.8) : DesignSystem.Colors.secondary.opacity(0.3),
                            lineWidth: todaysPost != nil ? DesignSystem.Dimensions.borderWidthThick : DesignSystem.Dimensions.borderWidthThin
                                )
                        .frame(
                            width: DesignSystem.Dimensions.visionCardWidth,
                            height: DesignSystem.Dimensions.visionCardHeight
                        )
                        }
                    }
            .buttonStyle(PlainButtonStyle())
            .scaleEffect(scale)
            .opacity(opacity)
            .blur(radius: blur)
            
            // Vision details - only show when in focus
            if showText {
                VStack(spacing: DesignSystem.Spacing.xs) {
                    // Vision action only - allow to extend beyond card width, stay on one line
                    Text(vision.action)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DesignSystem.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                        .fixedSize(horizontal: true, vertical: false) // Allow horizontal expansion, prevent wrapping
                    
                    // Reminder time
                    Text(formatReminderTime(vision.reminder_at))
                        .font(DesignSystem.Typography.small)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: true, vertical: false) // Also allow time to extend if needed
                }
                .scaleEffect(scale)
                .opacity(opacity)
                .frame(maxWidth: .infinity) // Center the text container
            }
        }
        .frame(maxWidth: .infinity) // Center the entire card
        .onAppear {
            loadMostRecentPhoto()
        }
    }
    
    private func formatReminderTime(_ timeString: String?) -> String {
        guard let timeString = timeString else { return "No time" }
        
        // Parse time string (assuming format like "18:30" or "18:30:00")
        let components = timeString.split(separator: ":")
        guard components.count >= 2,
              let hour = Int(components[0]),
              let minute = Int(components[1]) else {
            return timeString
        }
        
        // Convert to 12-hour format
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        
        if minute == 0 {
            return "\(displayHour) \(period)"
        } else {
            return String(format: "%d:%02d %@", displayHour, minute, period)
        }
    }
    
    private func loadMostRecentPhoto() {
        guard let visionId = vision.id else { return }
        
        isLoadingImage = true
        
        // Fetch the most recent post for this vision (not just today's)
        supabaseManager.fetchMostRecentPost(for: visionId) { post, error in
                DispatchQueue.main.async {
                self.isLoadingImage = false
                
                if let post = post,
                   !post.image_url_back.isEmpty {
                    
                    // Use ImageCache to load and cache the image
                    ImageCache.shared.downloadAndCache(url: post.image_url_back) { image in
                DispatchQueue.main.async {
                            self.recentImage = image
                }
            }
                }
            }
        }
    }
}

// Convenience initializer for carousel effects
extension TodaysVisionCard {
    func carouselEffect(
        scale: CGFloat,
        opacity: Double,
        blur: CGFloat,
        showText: Bool
    ) -> TodaysVisionCard {
        var card = self
        card.scale = scale
        card.opacity = opacity
        card.blur = blur
        card.showText = showText
        return card
    }
}

#Preview {
    let sampleVision = VisionModel(
        id: UUID(),
        user_id: UUID(),
        created_at: Date(),
        identity: "Morning Runner",
        action: "Run 5K",
        days: "Monday,Tuesday,Wednesday,Thursday,Friday",
        reminder_on: true,
        reminder_at: "07:00"
    )
    
        TodaysVisionCard(
            vision: sampleVision,
            todaysPost: nil,
            onTap: {}
        )
    .frame(width: DesignSystem.Dimensions.visionCardWidth, height: 300)
    .background(DesignSystem.Colors.background)
    .environmentObject(SupabaseManager.shared)
}
