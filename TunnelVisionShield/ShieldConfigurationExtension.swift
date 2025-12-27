import ManagedSettingsUI
import ManagedSettings
import UIKit

/// Provides custom shield configuration for blocked apps during habit sessions.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitNameKey = "activeHabitName"
    private static let activeHabitEmojiKey = "activeHabitEmoji"
    
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        buildConfiguration(for: application.localizedDisplayName)
    }
    
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        buildConfiguration(for: application.localizedDisplayName)
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        buildConfiguration(for: webDomain.domain)
    }
    
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        buildConfiguration(for: webDomain.domain)
    }
    
    /// Gray color matching Figma design (#9F9F9F)
    private static let subtitleGray = UIColor(red: 159/255, green: 159/255, blue: 159/255, alpha: 1.0)
    
    private func buildConfiguration(for itemName: String?) -> ShieldConfiguration {
        let defaults = UserDefaults(suiteName: Self.appGroupId)
        let habitName = defaults?.string(forKey: Self.activeHabitNameKey) ?? "Focus"
        let habitEmoji = defaults?.string(forKey: Self.activeHabitEmojiKey) ?? "🎯"
        let appName = itemName ?? "this app"
        
        // Format: "You were about to open [app]" + spacing + "Blocked by Habit: [emoji] [name]"
        let subtitleText = "You were about to open \(appName)\n\nBlocked by habit: \(habitEmoji) \(habitName)"
        
        return ShieldConfiguration(
            backgroundBlurStyle: nil, // Pure black, no blur per Figma design
            backgroundColor: .black,
            icon: UIImage(named: "logo", in: Bundle(for: ShieldConfigurationExtension.self), compatibleWith: nil) ?? UIImage(systemName: "lock.shield.fill"),
            title: ShieldConfiguration.Label(text: "Stay Focused", color: .white),
            subtitle: ShieldConfiguration.Label(
                text: subtitleText,
                color: Self.subtitleGray
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Close", color: .black),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: nil // No secondary button
        )
    }
}

