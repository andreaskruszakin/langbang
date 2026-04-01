import Combine
import Foundation
import Observation

@MainActor
@Observable
final class HabitRowTimeTicker {
    private(set) var now: Date = Date.now
    private var timer: AnyCancellable?

    init(interval: TimeInterval = 1) {
        timer = Timer.publish(every: interval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] in
                self?.now = $0
            }
    }
}
