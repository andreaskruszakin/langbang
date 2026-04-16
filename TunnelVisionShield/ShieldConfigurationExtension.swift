import ManagedSettingsUI
import ManagedSettings
import UIKit

/// Provides custom shield configuration for blocked apps during habit sessions.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let shieldBackground = UIColor.black
    private static let primaryText = UIColor(red: 18/255, green: 18/255, blue: 18/255, alpha: 1.0)
    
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
        let targetName = itemName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let subtitleText = makeSubtitle(for: targetName)
        
        return ShieldConfiguration(
            backgroundBlurStyle: nil,
            backgroundColor: Self.shieldBackground,
            icon: Self.eyesIcon(),
            title: ShieldConfiguration.Label(text: "Time’s Up!", color: .white),
            subtitle: ShieldConfiguration.Label(
                text: subtitleText,
                color: .white
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Close", color: Self.primaryText),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Ask a Friend", color: .white)
        )
    }

    private func makeSubtitle(for targetName: String?) -> String {
        if let targetName, !targetName.isEmpty {
            return """
            You reached your daily limit for \(targetName).

            Ask a friend for more time.

            ✦

            Tap the notification to open TunnelVision.
            If you do not get one, open TunnelVision manually and check Limits.
            """
        }

        return """
        You reached your daily limit.

        Ask a friend for more time.

        ✦

        Tap the notification to open TunnelVision.
        If you do not get one, open TunnelVision manually and check Limits.
        """
    }

    private static func eyesIcon() -> UIImage? {
        let size = CGSize(width: 132, height: 64)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { _ in
            let text = "👀" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 62)
            ]
            let textSize = text.size(withAttributes: attributes)
            let origin = CGPoint(
                x: (size.width - textSize.width) / 2,
                y: (size.height - textSize.height) / 2
            )
            text.draw(at: origin, withAttributes: attributes)
        }
    }
}
