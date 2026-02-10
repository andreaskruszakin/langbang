import Foundation
import AmplitudeSwift

/// Amplitude-backed analytics service used across app flows.
@MainActor
final class AmplitudeAnalyticsService: AnalyticsServiceProtocol, @unchecked Sendable {
    private let amplitude: Amplitude

    init(apiKey: String, useEUDataRegion: Bool) {
        let configuration = Configuration(apiKey: apiKey)
        configuration.serverZone = useEUDataRegion ? .EU : .US

        #if DEBUG
        configuration.logLevel = .debug
        #endif

        self.amplitude = Amplitude(configuration: configuration)
    }

    nonisolated func logEvent(_ name: String, parameters: [String: Any]?) {
        guard !name.isEmpty else { return }
        Task { @MainActor [weak self] in
            self?.amplitude.track(eventType: name, eventProperties: parameters)
        }
    }

    nonisolated func setUserProperty(_ name: String, value: String?) {
        guard !name.isEmpty else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let identify = Identify()
            if let value {
                _ = identify.set(property: name, value: value)
            } else {
                _ = identify.unset(property: name)
            }
            self.amplitude.identify(identify: identify)
        }
    }

    nonisolated func setUserId(_ userId: String?) {
        Task { @MainActor [weak self] in
            self?.amplitude.setUserId(userId: userId)
        }
    }
}
