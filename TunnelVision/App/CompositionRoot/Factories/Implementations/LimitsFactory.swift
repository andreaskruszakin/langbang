import Foundation

@MainActor
final class LimitsFactory: LimitsViewModelFactory {
    private let limitsService: LimitsServiceProtocol
    private let blockingService: LimitsBlockingService

    init(limitsService: LimitsServiceProtocol, blockingService: LimitsBlockingService) {
        self.limitsService = limitsService
        self.blockingService = blockingService
    }

    func makeLimitsViewModel() -> LimitsViewModel {
        LimitsViewModel(service: limitsService, blockingService: blockingService)
    }
}
