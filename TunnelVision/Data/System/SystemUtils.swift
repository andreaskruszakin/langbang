import Foundation
import StoreKit
import UIKit

// MARK: - AppShareHelper

/// Helper for sharing TunnelVision app with friends
public enum AppShareHelper {
    
    // MARK: - App Store / TestFlight URLs
    
    /// App Store URL for sharing (use when app is live on App Store)
    static let appStoreURL = "https://apps.apple.com/app/tunnelvision-daily-routine/id6752546483"

    /// App Store URL for opening the listing in the App Store app
    static let appStoreOpenURL = "itms-apps://apps.apple.com/app/tunnelvision-daily-routine/id6752546483"
    
    /// TestFlight URL (use during beta testing)
    static let testFlightURL = "https://testflight.apple.com/join/KUgfJ753"
    
    /// Current share URL - change this when transitioning from TestFlight to App Store
    static var shareURL: String {
        // TODO: Change to appStoreURL when app is live on App Store
        #if DEBUG
        return testFlightURL
        #else
        return appStoreURL
        #endif
    }

    // MARK: - Ratings

    /// Trigger in-app review flow without sending users to the App Store.
    @MainActor
    @discardableResult
    public static func rateApp() -> Bool {
        guard let scene = KeyWindowProvider.keyWindow()?.windowScene else {
            #if DEBUG
            print("⚠️ [ReviewPrompt] rateApp skipped: no active windowScene")
            #endif
            return false
        }
        #if DEBUG
        print("🚀 [ReviewPrompt] rateApp requesting native prompt in scene=\(scene.session.persistentIdentifier)")
        #endif
        if #available(iOS 18.0, *) {
            AppStore.requestReview(in: scene)
        } else {
            SKStoreReviewController.requestReview(in: scene)
        }
        #if DEBUG
        print("✅ [ReviewPrompt] rateApp request API invoked")
        #endif
        return true
    }
    
    // MARK: - Share Messages
    
    /// Default share message for inviting friends
    static let defaultShareMessage = """
    Hey, consider this your "get your life together" invite. I'm using Tunnelvision to build better habits and stay focused — let's do this together. Try it free for 7 days and we can keep each other accountable.
    """
    
    /// Share message with profile username
    static func shareMessageWithProfile(username: String) -> String {
        """
        Hey, consider this your "get your life together" invite. I'm using Tunnelvision to build better habits and stay focused — let's do this together. Try it free for 7 days and we can keep each other accountable.
        
        Add me: @\(username)
        """
    }
    
    // MARK: - Share Actions
    
    /// Share the app with the default message
    @MainActor
    public static func shareApp(from viewController: UIViewController? = nil) {
        // Combine message and URL into single string so all apps receive both
        let shareText = """
        \(defaultShareMessage)
        
        \(shareURL)
        """
        
        presentShareSheet(items: [shareText], from: viewController)
    }
    
    /// Share the app with profile username included
    @MainActor
    public static func shareProfile(username: String, from viewController: UIViewController? = nil) {
        // Combine message and URL into single string so all apps receive both
        let shareText = """
        \(shareMessageWithProfile(username: username))
        
        \(shareURL)
        """
        
        presentShareSheet(items: [shareText], from: viewController)
    }
    
    // MARK: - Private
    
    @MainActor
    private static func presentShareSheet(items: [Any], from viewController: UIViewController?) {
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        
        // Exclude some activity types that don't make sense
        activityVC.excludedActivityTypes = [
            .assignToContact,
            .addToReadingList,
            .openInIBooks,
            .markupAsPDF
        ]
        
        // Find the topmost presented view controller
        guard let presenter = viewController ?? findTopmostViewController() else {
            return
        }
        
        // Handle iPad popover presentation
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        
        presenter.present(activityVC, animated: true)
    }
    
    /// Finds the topmost presented view controller to present from
    @MainActor
    private static func findTopmostViewController() -> UIViewController? {
        guard let rootVC = KeyWindowProvider.keyWindow()?.rootViewController else {
            return nil
        }
        
        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        
        return topVC
    }
}
