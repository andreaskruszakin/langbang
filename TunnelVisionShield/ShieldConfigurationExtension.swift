import ManagedSettingsUI
import ManagedSettings
import UIKit

/// Provides custom shield configuration for blocked apps during habit sessions.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitNameKey = "activeHabitName"
    private static let activeHabitEmojiKey = "activeHabitEmoji"
    private static let shieldBackground = UIColor(red: 22/255, green: 22/255, blue: 23/255, alpha: 1.0)
    private static let subtitleGray = UIColor(red: 168/255, green: 168/255, blue: 173/255, alpha: 1.0)
    private static let primaryText = UIColor(red: 28/255, green: 28/255, blue: 30/255, alpha: 1.0)
    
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

    private func buildConfiguration(for itemName: String?) -> ShieldConfiguration {
        let defaults = UserDefaults(suiteName: Self.appGroupId)
        let habitName = defaults?.string(forKey: Self.activeHabitNameKey) ?? "Focus"
        let habitEmoji = defaults?.string(forKey: Self.activeHabitEmojiKey) ?? "🎯"
        let targetName = itemName?.trimmingCharacters(in: .whitespacesAndNewlines)

        let contextLine: String
        if let targetName, !targetName.isEmpty {
            contextLine = "\(habitEmoji) \(habitName) is blocking \(targetName) right now."
        } else {
            contextLine = "\(habitEmoji) \(habitName) is protecting your focus right now."
        }

        let subtitleText = """
        "Once your brain has become accustomed to on-demand distraction, it's not ready for deep work."

        —Cal Newport, Deep Work

        \(contextLine)
        """
        
        return ShieldConfiguration(
            backgroundBlurStyle: nil,
            backgroundColor: Self.shieldBackground,
            icon: UIImage(named: "logo", in: Bundle(for: ShieldConfigurationExtension.self), compatibleWith: nil) ?? UIImage(systemName: "lock.shield.fill"),
            title: ShieldConfiguration.Label(text: "Protect your focus", color: .white),
            subtitle: ShieldConfiguration.Label(
                text: subtitleText,
                color: Self.subtitleGray
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Build your habit", color: Self.primaryText),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: nil
        )
    }
}
