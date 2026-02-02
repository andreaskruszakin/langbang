import Foundation

public final class VisionFacade: VisionFacadeProtocol {
    public let repository: VisionRepositoryProtocol
    public let service: VisionServiceProtocol
    public let manager: VisionManaging
    
    public init(
        repository: VisionRepositoryProtocol,
        service: VisionServiceProtocol,
        manager: VisionManaging
    ) {
        self.repository = repository
        self.service = service
        self.manager = manager
    }
}
