import Foundation

@MainActor
public protocol URLOpeningProtocol {
    func open(_ url: URL)
}
