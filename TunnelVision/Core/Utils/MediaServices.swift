import Foundation
import UIKit
import CryptoKit

// MARK: - Protocols

protocol ImageCaching: AnyObject {
    func removeImage(for url: String)
}

// MARK: - ImageCache

/// High-performance image cache manager to reduce bandwidth usage by avoiding re-downloads
final class ImageCache: ImageCaching {
    static let shared = ImageCache()
    
    private let memoryCache = NSCache<NSString, UIImage>()
    private let diskCacheDirectory: URL
    private let diskQueue = DispatchQueue(label: "com.tunnelvision.imagecache.disk", qos: .utility)
    
    private let maxMemoryCacheSize: Int = 50 * 1024 * 1024  // 50MB
    private let maxDiskCacheSize: Int = 200 * 1024 * 1024   // 200MB
    
    private let session: URLSession
    
    private init() {
        memoryCache.totalCostLimit = maxMemoryCacheSize
        memoryCache.countLimit = 100

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.multipathServiceType = .handover
        self.session = URLSession(configuration: config)
        
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        diskCacheDirectory = cacheDir.appendingPathComponent("ImageCache")
        try? FileManager.default.createDirectory(at: diskCacheDirectory, withIntermediateDirectories: true)
        
        cleanupOldCache()
    }
    
    func getImage(for url: String) -> UIImage? {
        let key = cacheKey(for: url)
        if let memoryImage = memoryCache.object(forKey: key) {
            return memoryImage
        }
        if let diskImage = loadImageFromDisk(key: key) {
            storeImageInMemory(diskImage, key: key)
            return diskImage
        }
        return nil
    }
    
    func setImage(_ image: UIImage, for url: String) {
        let key = cacheKey(for: url)
        storeImageInMemory(image, key: key)
        diskQueue.async { [weak self] in
            self?.storeImageOnDisk(image, key: key)
        }
    }
    
    func downloadAndCache(url: String, offlineFallback: Bool = false, completion: @escaping (UIImage?) -> Void) {
        if let cachedImage = getImage(for: url) {
            completion(cachedImage)
            return
        }
        
        func attemptDownload(_ urlString: String, attempt: Int, triedJPEG: Bool, completion: @escaping (UIImage?) -> Void) {
            guard let url = URL(string: urlString) else {
                completion(nil)
                return
            }
            var request = URLRequest(url: url)
            request.cachePolicy = offlineFallback ? .returnCacheDataElseLoad : .useProtocolCachePolicy
            session.dataTask(with: request) { [weak self] data, response, error in
                guard let data = data, let image = UIImage(data: data) else {
                    if urlString.contains("/storage/v1/render/") && urlString.contains("format=webp") && !triedJPEG {
                        if var comps = URLComponents(string: urlString) {
                            var items = comps.queryItems ?? []
                            for i in 0..<(items.count) {
                                if items[i].name == "format" {
                                    items[i] = URLQueryItem(name: "format", value: "jpeg")
                                }
                            }
                            comps.queryItems = items
                            if let next = comps.string {
                                attemptDownload(next, attempt: attempt + 1, triedJPEG: true, completion: completion)
                                return
                            }
                        }
                    }
                    if urlString.contains("/storage/v1/render/image/") {
                        if var comps = URLComponents(string: urlString) {
                            comps.queryItems = nil
                            let path = comps.path
                            if let range = path.range(of: "/storage/v1/render/image/") {
                                let rest = path[range.upperBound...]
                                comps.path = "/storage/v1/object/" + String(rest)
                            }
                            if let next = comps.string {
                                attemptDownload(next, attempt: attempt + 1, triedJPEG: triedJPEG, completion: completion)
                                return
                            }
                        }
                    }
                    completion(nil)
                    return
                }
                self?.setImage(image, for: urlString)
                completion(image)
            }.resume()
        }
        attemptDownload(url, attempt: 1, triedJPEG: false) { image in
            DispatchQueue.main.async { completion(image) }
        }
    }
    
    func removeImage(for url: String) {
        let key = cacheKey(for: url)
        memoryCache.removeObject(forKey: key)
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        try? FileManager.default.removeItem(at: fileURL)
    }

    func clearCache() {
        memoryCache.removeAllObjects()
        try? FileManager.default.removeItem(at: diskCacheDirectory)
        try? FileManager.default.createDirectory(at: diskCacheDirectory, withIntermediateDirectories: true)
    }
    
    // MARK: - Private
    
    private func cacheKey(for url: String) -> NSString {
        let digest = SHA256.hash(data: Data(url.utf8))
        return digest.map { String(format: "%02x", $0) }.joined() as NSString
    }
    
    private func storeImageInMemory(_ image: UIImage, key: NSString) {
        let cost = Int(image.size.width * image.size.height * 4)
        memoryCache.setObject(image, forKey: key, cost: cost)
    }
    
    private func storeImageOnDisk(_ image: UIImage, key: NSString) {
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        guard let data = image.jpegData(compressionQuality: 0.8) else { return }
        try? data.write(to: fileURL)
    }
    
    private func loadImageFromDisk(key: NSString) -> UIImage? {
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }
    
    private func cleanupOldCache() {
        // Simple size-based cleanup logic
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(at: diskCacheDirectory, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else { return }
        
        var files: [(url: URL, date: Date, size: Int64)] = []
        var totalSize: Int64 = 0
        
        for case let fileURL as URL in enumerator {
            if let rv = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
               let date = rv.contentModificationDate, let size = rv.fileSize {
                files.append((url: fileURL, date: date, size: Int64(size)))
                totalSize += Int64(size)
            }
        }
        
        if totalSize > Int64(maxDiskCacheSize) {
            files.sort { $0.date < $1.date }
            var currentSize = totalSize
            for file in files {
                if currentSize <= Int64(maxDiskCacheSize) { break }
                try? fileManager.removeItem(at: file.url)
                currentSize -= file.size
            }
        }
    }
}

// MARK: - AvatarImageLoader

final class AvatarImageLoader {
    static let shared = AvatarImageLoader()
    private init() {}

    func loadImage(transformedURL: String, originalURL: String?, forceRefresh: Bool = false) async -> UIImage? {
        if forceRefresh {
            ImageCache.shared.removeImage(for: transformedURL)
            if let originalURL { ImageCache.shared.removeImage(for: originalURL) }
        }

        if let cached = ImageCache.shared.getImage(for: transformedURL) {
            return cached
        }

        return await withCheckedContinuation { continuation in
            ImageCache.shared.downloadAndCache(url: transformedURL) { image in
                if let image {
                    continuation.resume(returning: image)
                } else if let originalURL {
                    ImageCache.shared.downloadAndCache(url: originalURL) { fallbackImage in
                        continuation.resume(returning: fallbackImage)
                    }
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

// MARK: - ImageCompression

enum ImageCompression {
    enum CompressionLevel {
        case low, medium, high, maximum
        var jpegQuality: CGFloat {
            switch self {
            case .low: return 0.3
            case .medium: return 0.6
            case .high: return 0.8
            case .maximum: return 0.9
            }
        }
    }
    
    enum ImageSize {
        case thumbnail, medium, large, original
        var maxDimension: CGFloat {
            switch self {
            case .thumbnail: return 320
            case .medium: return 1066
            case .large: return 1600
            case .original: return .greatestFiniteMagnitude
            }
        }
    }

    static func prepareImageForUpload(_ image: UIImage, maxDimension: CGFloat = 1080, maxBytes: Int = 500 * 1024) -> Data? {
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

    static func compressForUpload(image: UIImage, targetSize: ImageSize = .medium, quality: CompressionLevel = .medium) -> Data? {
        let resized = resizeImage(image, maxDimension: targetSize.maxDimension)
        return resized.jpegData(compressionQuality: quality.jpegQuality)
    }
    
    private static func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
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

// MARK: - SupabaseImageURL

enum SupabaseImageURL {
    static func transformed(_ original: String, width: Int, height: Int? = nil, quality: Int = 60, resize: String = "contain", format: String? = nil, dpr: Int? = nil) -> String {
        guard let url = URL(string: original), var comps = URLComponents(url: url, resolvingAgainstBaseURL: false), comps.path.contains("/storage/v1/") else { return original }

        let renderPrefix = "/storage/v1/render/image/public/"
        let objectPrefix = "/storage/v1/object/public/"

        if !comps.path.hasPrefix(renderPrefix) {
            guard let range = comps.path.range(of: objectPrefix) else { return original }
            comps.path = renderPrefix + comps.path[range.upperBound...]
        }

        var items = [URLQueryItem(name: "width", value: String(width)), URLQueryItem(name: "quality", value: String(quality)), URLQueryItem(name: "resize", value: resize), URLQueryItem(name: "height", value: String(height ?? width))]
        if let format, !format.isEmpty { items.append(URLQueryItem(name: "format", value: format)) }
        if let dpr = dpr, dpr > 1 { items.append(URLQueryItem(name: "dpr", value: String(dpr))) }
        comps.queryItems = items
        return comps.string ?? original
    }

    static func avatar(_ original: String, size: AvatarSize, scale: CGFloat = UIScreen.main.scale) -> String {
        let dimension = Int(size.rawValue) * Int(max(ceil(scale), 1))
        return transformed(original, width: dimension, height: dimension, quality: 85, resize: "cover")
    }

    static func fallbackObjectURL(from renderURL: String) -> String? {
        guard var comps = URLComponents(string: renderURL) else { return nil }
        let renderPrefix = "/storage/v1/render/image/public/"
        guard comps.path.hasPrefix(renderPrefix) else { return nil }
        comps.path = "/storage/v1/object/public/" + comps.path.dropFirst(renderPrefix.count)
        comps.queryItems = nil
        return comps.string
    }
}

// MARK: - Extensions

extension UIImage {
    func compressedForUpload() -> Data? { ImageCompression.compressForUpload(image: self) }
    func compressedForThumbnail() -> Data? { ImageCompression.compressForUpload(image: self, targetSize: .thumbnail, quality: .low) }
    func compressedForProfile() -> Data? { ImageCompression.compressForUpload(image: self, targetSize: .large, quality: .high) }
}

extension URLSession {
    func cachedImage(from url: String, completion: @escaping (UIImage?) -> Void) {
        ImageCache.shared.downloadAndCache(url: url, completion: completion)
    }
}
