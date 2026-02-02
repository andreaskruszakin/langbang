import Foundation
import SwiftUI

@MainActor
enum AppContainerRegistry {
    static var shared: AppContainerProtocol?
    static var missingEnvCount: Int = 0
    static var isEnvironmentReady: Bool = false
    static var hasInjectedEnvironment: Bool = false

    static func markEnvironmentReady() {
        isEnvironmentReady = true
    }

    static func logMissingEnvironment() {
        #if DEBUG
        missingEnvCount += 1
        guard missingEnvCount <= 3 else { return }
        print("⚠️ AppContainer missing from environment; falling back to registry instance. count=\(missingEnvCount)")
        let stack = Thread.callStackSymbols.prefix(12).joined(separator: "\n")
        print("⚠️ AppContainer missing stack:\n\(stack)")
        #endif
    }
}