import Foundation

public protocol VisionFacadeProtocol: AnyObject {
    var repository: VisionRepositoryProtocol { get }
    var service: VisionServiceProtocol { get }
    var manager: VisionManaging { get }
}
