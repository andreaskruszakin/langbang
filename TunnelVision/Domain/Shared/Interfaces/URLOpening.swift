import Foundation

@MainActor
public protocol URLOpening {
    func open(_ url: URL)
}
