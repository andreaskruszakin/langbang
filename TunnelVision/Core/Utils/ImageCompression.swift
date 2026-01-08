import UIKit

/// Utility class for compressing images before upload to reduce bandwidth usage
class ImageCompression {
    
    /// Image compression quality levels
    enum CompressionLevel {
        case low      // 0.3 quality - for thumbnails
        case medium   // 0.6 quality - for regular posts  
        case high     // 0.8 quality - for profile images
        case maximum  // 0.9 quality - for important images
        
        var jpegQuality: CGFloat {
            switch self {
            case .low: return 0.3
            case .medium: return 0.6
            case .high: return 0.8
            case .maximum: return 0.9
            }
        }
    }
    
    /// Prepares an image for upload: resize longest side to <= maxDimension and compress to <= maxBytes
    /// Defaults: 1080px longest side, <= 500 KB, target quality around 0.6
    static func prepareImageForUpload(_ image: UIImage, maxDimension: CGFloat = 1080, maxBytes: Int = 500 * 1024) -> Data? {
        let resized = resizeImage(image, maxDimension: maxDimension)
        // Binary search JPEG quality between 0.3 and 0.8 to fit under maxBytes
        var low: CGFloat = 0.3
        var high: CGFloat = 0.8
        var bestData: Data?
        for _ in 0..<6 { // 6 iterations are enough for convergence
            let mid = (low + high) / 2
            guard let data = resized.jpegData(compressionQuality: mid) else { break }
            if data.count > maxBytes {
                high = mid
            } else {
                bestData = data
                low = mid
            }
        }
        // Fallback if still too large or nil
        if let bestData = bestData { return bestData }
        return resized.jpegData(compressionQuality: 0.6)
    }

    /// Creates a small thumbnail (~200px longest side, <= 40KB)
    static func prepareThumbnail(_ image: UIImage, maxDimension: CGFloat = 200, maxBytes: Int = 40 * 1024) -> Data? {
        let resized = resizeImage(image, maxDimension: maxDimension)
        var low: CGFloat = 0.2
        var high: CGFloat = 0.5
        var bestData: Data?
        for _ in 0..<6 {
            let mid = (low + high) / 2
            guard let data = resized.jpegData(compressionQuality: mid) else { break }
            if data.count > maxBytes {
                high = mid
            } else {
                bestData = data
                low = mid
            }
        }
        if let bestData = bestData { return bestData }
        return resized.jpegData(compressionQuality: 0.3)
    }

    /// Maximum image dimensions for different use cases
    enum ImageSize {
        case thumbnail    // 240x320 for carousel cards
        case medium       // 800x1066 for post viewing
        case large        // 1200x1600 for profile images
        case original     // Keep original size
        
        var maxDimension: CGFloat {
            switch self {
            case .thumbnail: return 320
            case .medium: return 1066
            case .large: return 1600
            case .original: return CGFloat.greatestFiniteMagnitude
            }
        }
    }
    
    /// Compresses an image for upload with specified size and quality
    /// - Parameters:
    ///   - image: The original UIImage
    ///   - targetSize: Maximum size for the image
    ///   - quality: Compression quality level
    /// - Returns: Compressed image data
    static func compressForUpload(
        image: UIImage,
        targetSize: ImageSize = .medium,
        quality: CompressionLevel = .medium
    ) -> Data? {
        
        print("🗜️ Original image size: \(image.size)")
        print("🗜️ Target max dimension: \(targetSize.maxDimension)")
        print("🗜️ Compression quality: \(quality.jpegQuality)")
        
        // Step 1: Resize image if needed
        let resizedImage = resizeImage(image, maxDimension: targetSize.maxDimension)
        
        // Step 2: Compress to JPEG with quality setting
        guard let compressedData = resizedImage.jpegData(compressionQuality: quality.jpegQuality) else {
            print("❌ Failed to compress image")
            return nil
        }
        
        let originalData = image.jpegData(compressionQuality: 1.0)
        let originalSize = originalData?.count ?? 0
        let compressedSize = compressedData.count
        let savingsPercent = originalSize > 0 ? (1.0 - Double(compressedSize) / Double(originalSize)) * 100 : 0
        
        print("✅ Image compressed successfully!")
        print("📊 Original size: \(ByteCountFormatter.string(fromByteCount: Int64(originalSize), countStyle: .file))")
        print("📊 Compressed size: \(ByteCountFormatter.string(fromByteCount: Int64(compressedSize), countStyle: .file))")
        print("📊 Savings: \(String(format: "%.1f", savingsPercent))%")
        
        return compressedData
    }
    
    /// Resizes an image to fit within the maximum dimension while maintaining aspect ratio
    private static func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        
        // If image is already smaller than max dimension, return original
        if max(size.width, size.height) <= maxDimension {
            return image
        }
        
        // Calculate new size maintaining aspect ratio
        let aspectRatio = size.width / size.height
        let targetSize: CGSize
        
        if size.width > size.height {
            // Landscape: limit width
            targetSize = CGSize(width: maxDimension, height: maxDimension / aspectRatio)
        } else {
            // Portrait: limit height
            targetSize = CGSize(width: maxDimension * aspectRatio, height: maxDimension)
        }
        
        print("🔄 Resizing from \(size) to \(targetSize)")
        
        // Resize the image
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        
        return resizedImage
    }
    
    /// Creates multiple sizes of an image for different use cases
    /// - Parameter image: Original image
    /// - Returns: Dictionary with different sized versions
    static func createMultipleSizes(from image: UIImage) -> [String: Data] {
        var results: [String: Data] = [:]
        
        // Create thumbnail version
        if let thumbnailData = compressForUpload(image: image, targetSize: .thumbnail, quality: .low) {
            results["thumbnail"] = thumbnailData
        }
        
        // Create medium version
        if let mediumData = compressForUpload(image: image, targetSize: .medium, quality: .medium) {
            results["medium"] = mediumData
        }
        
        // Create large version
        if let largeData = compressForUpload(image: image, targetSize: .large, quality: .high) {
            results["large"] = largeData
        }
        
        return results
    }
}

// MARK: - Convenience Extensions

extension UIImage {
    /// Quick compression for upload with default settings
    func compressedForUpload() -> Data? {
        return ImageCompression.compressForUpload(image: self)
    }
    
    /// Compress for thumbnail use (carousel cards)
    func compressedForThumbnail() -> Data? {
        return ImageCompression.compressForUpload(
            image: self,
            targetSize: .thumbnail,
            quality: .low
        )
    }
    
    /// Compress for profile image
    func compressedForProfile() -> Data? {
        return ImageCompression.compressForUpload(
            image: self,
            targetSize: .large,
            quality: .high
        )
    }
} 