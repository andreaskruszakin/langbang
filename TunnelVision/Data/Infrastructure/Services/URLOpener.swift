import Foundation
import UIKit

@MainActor
struct SystemURLOpener: URLOpening {
    func open(_ url: URL) {
        UIApplication.shared.open(url)
    }
}