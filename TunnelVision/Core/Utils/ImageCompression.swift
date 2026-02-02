import Foundation
import UIKit

// MARK: - ImageCompression

public enum ImageCompression {
    public enum CompressionLevel {
        case low, medium, high, maximum
        public var jpegQuality: CGFloat {
            switch self {
            case .low: return 0.3
            case .medium: return 0.6
            case .high: return 0.8
            case .maximum: return 0.9
            }
        }
    }
    
    public enum ImageSize {
        case thumbnail, medium, large, original
        public var maxDimension: CGFloat {
            switch self {
            case .thumbnail: return 320
            case .medium: return 1066
            case .large: return 1600
            case .original: return .greatestFiniteMagnitude
            }
        }
    }

    public static func prepareImageForUpload(_ image: UIImage, maxDimension: CGFloat = 1080, maxBytes: Int = 500 * 1024) -> Data? {
        let resized = resizeImage(image, maxDimension: maxDimension)
        var low: CGFloat = 0.3
        var high: CGFloat = 0.8
        var bestData: Data?
        for _ in 0..<6 {
            let mid = (low + high) / 2
            guard let data = resized.jpegData(compressionQuality: mid) else { break }
            if data.count > maxBytes { high = mid }
            else { bestData = data; low = mid }
        }
        return bestData ?? resized.jpegData(compressionQuality: 0.6)
    }

    public static func compressForUpload(image: UIImage, targetSize: ImageSize = .medium, quality: CompressionLevel = .medium) -> Data? {
        let resized = resizeImage(image, maxDimension: targetSize.maxDimension)
        return resized.jpegData(compressionQuality: quality.jpegQuality)
    }
    
    public static func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        if max(image.size.width, image.size.height) <= maxDimension { return image }
        let aspectRatio = image.size.width / image.size.height
        let targetSize = image.size.width > image.size.height 
            ? CGSize(width: maxDimension, height: maxDimension / aspectRatio)
            : CGSize(width: maxDimension * aspectRatio, height: maxDimension)
        
        return UIGraphicsImageRenderer(size: targetSize).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

// MARK: - Extensions

public extension UIImage {
    func compressedForUpload() -> Data? { ImageCompression.compressForUpload(image: self) }
    func compressedForThumbnail() -> Data? { ImageCompression.compressForUpload(image: self, targetSize: .thumbnail, quality: .low) }
    func compressedForProfile() -> Data? { ImageCompression.compressForUpload(image: self, targetSize: .large, quality: .high) }
}
