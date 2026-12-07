import Foundation
import UIKit

@MainActor
struct SystemURLOpener: URLOpeningProtocol {
    func open(_ url: URL) {
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}