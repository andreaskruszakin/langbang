import UIKit
import CryptoKit

protocol ImageCaching: AnyObject {
    func removeImage(for url: String)
}

/// High-performance image cache manager to reduce bandwidth usage by avoiding re-downloads
class ImageCache {
    static let shared = ImageCache()
    
    // Memory cache for quick access
    private let memoryCache = NSCache<NSString, UIImage>()
    
    // Disk cache directory
    private let diskCacheDirectory: URL
    private let diskQueue = DispatchQueue(label: "com.tunnelvision.imagecache.disk", qos: .utility)
    
    // Maximum cache sizes
    private let maxMemoryCacheSize: Int = 50 * 1024 * 1024  // 50MB
    private let maxDiskCacheSize: Int = 200 * 1024 * 1024   // 200MB
    
    private let session: URLSession
    
    private init() {
        // Configure memory cache
        memoryCache.totalCostLimit = maxMemoryCacheSize
        memoryCache.countLimit = 100 // Maximum 100 images in memory

        // Configure session
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.multipathServiceType = .handover
        self.session = URLSession(configuration: config)
        
        // Set up disk cache directory
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        diskCacheDirectory = cacheDir.appendingPathComponent("ImageCache")
        
        // Create directory if it doesn't exist
        try? FileManager.default.createDirectory(at: diskCacheDirectory, withIntermediateDirectories: true)
        
        print("📦 ImageCache initialized")
        print("📦 Memory limit: \(AppFormatters.byteCount.string(fromByteCount: Int64(maxMemoryCacheSize)))")
        print("📦 Disk cache: \(diskCacheDirectory.path)")
        
        // Clean up old cache on init
        cleanupOldCache()
    }
    
    // MARK: - Public API
    
    /// Retrieves an image from cache (memory first, then disk)
    /// - Parameter url: Image URL string
    /// - Returns: Cached UIImage if available
    func getImage(for url: String) -> UIImage? {
        let key = cacheKey(for: url)
        
        // Try memory cache first (fastest)
        if let memoryImage = memoryCache.object(forKey: key) {
            print("🏃‍♂️ Cache HIT (memory): \(url)")
            return memoryImage
        }
        
        // Try disk cache
        if let diskImage = loadImageFromDisk(key: key) {
            print("💾 Cache HIT (disk): \(url)")
            // Store in memory for next time
            storeImageInMemory(diskImage, key: key)
            return diskImage
        }
        
        print("❌ Cache MISS: \(url)")
        return nil
    }
    
    /// Stores an image in both memory and disk cache
    /// - Parameters:
    ///   - image: UIImage to cache
    ///   - url: URL string as cache key
    func setImage(_ image: UIImage, for url: String) {
        let key = cacheKey(for: url)
        
        // Store in memory
        storeImageInMemory(image, key: key)
        
        // Store on disk (async to avoid blocking)
        diskQueue.async { [weak self] in
            self?.storeImageOnDisk(image, key: key)
        }
        
        print("💾 Cached image: \(url)")
    }
    
    /// Downloads and caches an image with resilient fallbacks
    /// - Parameters:
    ///   - url: Image URL string (can be Supabase render URL)
    ///   - offlineFallback: If true, uses returnCacheDataElseLoad; else useProtocolCachePolicy
    ///   - completion: Completion handler with downloaded image
    func downloadAndCache(url: String, offlineFallback: Bool = false, completion: @escaping (UIImage?) -> Void) {
        // Check cache first
        if let cachedImage = getImage(for: url) {
            completion(cachedImage)
            return
        }
        
        // Download if not cached
        guard URL(string: url) != nil else {
            print("❌ Invalid URL: \(url)")
            completion(nil)
            return
        }
        
        func attemptDownload(_ urlString: String, attempt: Int, triedJPEG: Bool, completion: @escaping (UIImage?) -> Void) {
            guard let url = URL(string: urlString) else {
                print("❌ Invalid URL: \(urlString)")
                completion(nil)
                return
            }
            print("⬇️ Downloading image [attempt #\(attempt)]: \(urlString)")
            var request = URLRequest(url: url)
            request.cachePolicy = offlineFallback ? .returnCacheDataElseLoad : .useProtocolCachePolicy
            session.dataTask(with: request) { [weak self] data, response, error in
                if let error = error {
                    print("❌ Download failed: \(error.localizedDescription)")
                    completion(nil)
                    return
                }
                if let http = response as? HTTPURLResponse {
                    let ct = http.value(forHTTPHeaderField: "Content-Type") ?? "(unknown)"
                    print("ℹ️ HTTP status=\(http.statusCode) content-type=\(ct)")
                }
                guard let data = data, let image = UIImage(data: data) else {
                    print("❌ Invalid image data")
                    // Fallback 1: If using webp, retry with jpeg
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
                    // Fallback 2: Strip render → object and remove query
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
                // Cache and return
                self?.setImage(image, for: urlString)
                print("✅ Downloaded and cached: \(urlString)")
                completion(image)
            }.resume()
        }
        attemptDownload(url, attempt: 1, triedJPEG: false) { image in
            DispatchQueue.main.async { completion(image) }
        }
    }
    
    /// Removes a specific image from cache
    /// - Parameter url: URL string of the image to remove
    func removeImage(for url: String) {
        let key = cacheKey(for: url)
        
        // Remove from memory cache
        memoryCache.removeObject(forKey: key)
        
        // Remove from disk cache
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        try? FileManager.default.removeItem(at: fileURL)
        
        #if DEBUG
        print("🗑️ Removed cached image: \(url)")
        #endif
    }

    /// Clears all cached images
    func clearCache() {
        // Clear memory cache
        memoryCache.removeAllObjects()
        
        // Clear disk cache
        try? FileManager.default.removeItem(at: diskCacheDirectory)
        try? FileManager.default.createDirectory(at: diskCacheDirectory, withIntermediateDirectories: true)
        
        print("🗑️ Cache cleared")
    }
    
    /// Gets current cache size information
    func getCacheInfo() -> (memoryCount: Int, diskSize: Int64) {
        let memoryCount = memoryCache.countLimit
        let diskSize = getDiskCacheSize()
        return (memoryCount, diskSize)
    }
    
    // MARK: - Private Methods
    
    private func cacheKey(for url: String) -> NSString {
        // Stable SHA-256 hash key (consistent across launches)
        let digest = SHA256.hash(data: Data(url.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return hex as NSString
    }
    
    private func storeImageInMemory(_ image: UIImage, key: NSString) {
        // Estimate memory cost of image
        let cost = Int(image.size.width * image.size.height * 4) // 4 bytes per pixel (RGBA)
        memoryCache.setObject(image, forKey: key, cost: cost)
    }
    
    private func storeImageOnDisk(_ image: UIImage, key: NSString) {
        let fileURL = diskCacheDirectory.appendingPathComponent(key as String)
        
        // Compress image for disk storage
        guard let data = image.jpegData(compressionQuality: 0.8) else { return }
        
        do {
            try data.write(to: fileURL)
        } catch {
            print("❌ Failed to save to disk cache: \(error)")
        }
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
    
    private func getDiskCacheSize() -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: diskCacheDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        
        var totalSize: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let fileSize = resourceValues.fileSize {
                totalSize += Int64(fileSize)
            }
        }
        
        return totalSize
    }
    
    private func cleanupOldCache() {
        let cacheSize = getDiskCacheSize()
        
        guard cacheSize > maxDiskCacheSize else { return }
        
        print("🧹 Disk cache too large (\(AppFormatters.byteCount.string(fromByteCount: cacheSize))), cleaning up...")
        
        // Get all cache files with modification dates
        guard let enumerator = FileManager.default.enumerator(
            at: diskCacheDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]
        ) else { return }
        
        var files: [(url: URL, date: Date, size: Int64)] = []
        
        for case let fileURL as URL in enumerator {
            if let resourceValues = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
               let modificationDate = resourceValues.contentModificationDate,
               let fileSize = resourceValues.fileSize {
                files.append((url: fileURL, date: modificationDate, size: Int64(fileSize)))
            }
        }
        
        // Sort by modification date (oldest first)
        files.sort { $0.date < $1.date }
        
        // Remove oldest files until we're under the limit
        var currentSize = cacheSize
        for file in files {
            if currentSize <= maxDiskCacheSize { break }
            
            try? FileManager.default.removeItem(at: file.url)
            currentSize -= file.size
        }
        
        print("✅ Cleaned up disk cache, new size: \(AppFormatters.byteCount.string(fromByteCount: currentSize))")
    }
}

extension ImageCache: ImageCaching {}

// MARK: - Convenience Extension for URLSession

extension URLSession {
    /// Downloads an image with caching
    func cachedImage(from url: String, completion: @escaping (UIImage?) -> Void) {
        ImageCache.shared.downloadAndCache(url: url, completion: completion)
    }
} 
