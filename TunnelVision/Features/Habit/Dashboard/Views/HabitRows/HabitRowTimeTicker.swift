import Combine
import Foundation

@MainActor
final class HabitRowTimeTicker: ObservableObject {
    @Published private(set) var now: Date = Date()
    private var timer: AnyCancellable?

    init(interval: TimeInterval = 1) {
        timer = Timer.publish(every: interval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] in
                self?.now = $0
            }
    }
}
