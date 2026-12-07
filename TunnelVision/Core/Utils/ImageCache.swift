import Foundation
import UIKit
import CryptoKit
import Observation

// MARK: - Protocols

public protocol ImageCaching: AnyObject {
    func getImage(for url: String) -> UIImage?
    /// The cached image, read from disk off the main thread when it is not in memory.
    func cachedImage(for url: String) async -> UIImage?
    func setImage(_ image: UIImage, for url: String)
    func removeImage(for url: String)
    func clearCache()
    func downloadAndCache(url: String, offlineFallback: Bool, completion: @escaping (UIImage?) -> Void)
}

// MARK: - ImageCache

/// High-performance image cache manager to reduce bandwidth usage by avoiding re-downloads.
/// generic, app-agnostic infrastructure.
@Observable
public final class ImageCache: ImageCaching {
    
    private let memoryCache = NSCache<NSString, UIImage>()
    private let diskCacheDirectory: URL
    private let diskQueue = DispatchQueue(label: "com.tunnelvision.imagecache.disk", qos: .utility)
    
    private let maxMemoryCacheSize: Int = 50 * 1024 * 1024  // 50MB
    private let maxDiskCacheSize: Int = 200 * 1024 * 1024   // 200MB
    
    private let session: URLSession
    
    public init() {
        memoryCache.totalCostLimit = maxMemoryCacheSize
        memoryCache.countLimit = 100

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.multipathServiceType = .handover
        self.session = URLSession(configuration: config)
        
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        diskCacheDirectory = cacheDir.appendingPathComponent("ImageCache")
        try? FileManager.default.createDirectory(at: diskCacheDirectory, withIntermediateDirectories: true)

        // Enumerating and pruning the folder held up launch on the main thread.
        diskQueue.async { [weak self] in
            self?.cleanupOldCache()
        }
    }
    
    public func getImage(for url: String) -> UIImage? {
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
    
    public func cachedImage(for url: String) async -> UIImage? {
        let key = cacheKey(for: url)
        if let memoryImage = memoryCache.object(forKey: key) {
            return memoryImage
        }
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        let diskImage = await withCheckedContinuation { continuation in
            diskQueue.async {
                continuation.resume(returning: Self.readImage(at: fileURL))
            }
        }
        if let diskImage {
            storeImageInMemory(diskImage, key: key)
        }
        return diskImage
    }

    public func setImage(_ image: UIImage, for url: String) {
        let key = cacheKey(for: url)
        storeImageInMemory(image, key: key)
        diskQueue.async { [weak self] in
            self?.storeImageOnDisk(image, key: key)
        }
    }
    
    public func downloadAndCache(url: String, offlineFallback: Bool = false, completion: @escaping (UIImage?) -> Void) {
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
                    // This logic seems specific to Supabase/Render API but is kept for compatibility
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
            Task { @MainActor in
                completion(image)
            }
        }
    }
    
    public func removeImage(for url: String) {
        let key = cacheKey(for: url)
        memoryCache.removeObject(forKey: key)
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        diskQueue.async {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    public func clearCache() {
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
        Self.readImage(at: diskCacheDirectory.appendingPathComponent(key as String))
    }

    private static func readImage(at fileURL: URL) -> UIImage? {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }
    
    private func cleanupOldCache() {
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
