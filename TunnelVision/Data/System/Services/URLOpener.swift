import Foundation
import UIKit

@MainActor
protocol URLOpening {
    func open(_ url: URL)
}

@MainActor
struct SystemURLOpener: URLOpening {
    func open(_ url: URL) {
        UIApplication.shared.open(url)
    }
}
