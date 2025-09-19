import Foundation
import UIKit
import SwiftUI

// MARK: Colors
extension Colors.UIKit {
    // Registered from play
    static var registeredFoundations: [String: UIColor] = [:]

    /// Helper for light/dark mode
    static func themed(playId: String, light: UIColor, dark: UIColor? = nil) -> UIColor {
        return UIColor(dynamicProvider: { ($0.userInterfaceStyle == .dark) ? dark ?? light : light })
    }
}

extension Colors.SwiftUI { }
