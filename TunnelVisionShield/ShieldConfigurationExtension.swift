import ManagedSettingsUI
import ManagedSettings
import UIKit

/// Provides custom shield configuration for blocked apps during habit sessions.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitKey = "activeHabitName"
    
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
        let habitName = UserDefaults(suiteName: Self.appGroupId)?.string(forKey: Self.activeHabitKey) ?? "your focus session"
        let appName = itemName ?? "this app"
        
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterialDark,
            backgroundColor: UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1.0),
            icon: UIImage(systemName: "lock.shield.fill"),
            title: ShieldConfiguration.Label(text: "Stay Focused", color: .white),
            subtitle: ShieldConfiguration.Label(
                text: "You were about to open \(appName) during \(habitName)",
                color: UIColor.white.withAlphaComponent(0.7)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Close", color: .black),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Leave the flow",
                color: UIColor.white.withAlphaComponent(0.5)
            )
        )
    }
}
