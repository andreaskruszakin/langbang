import AVFoundation
import SwiftUI
import UIKit

/// A preview of the next speaker or the frame where the opening word is spoken.
struct ClipFrame: View {
    let url: URL?
    let seconds: Double
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.black.opacity(0.08)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            }
        }
        .clipped()
        // A filled frame overflows its box, and clipping only cuts the drawing: without this a
        // card's frame caught taps meant for the filters above the grid.
        .contentShape(Rectangle())
        .accessibilityHidden(true)
        .task(id: "\(url?.lastPathComponent ?? "")@\(seconds)") {
            guard let url else { return }
            let frame = await FrameCache.shared.frame(url: url, seconds: seconds)
            withAnimation(LBMotion.press) { image = frame }
        }
    }
}

/// Cut frames, keyed by file and time.
@MainActor
final class FrameCache {
    static let shared = FrameCache()
    private let cache = NSCache<NSString, UIImage>()

    /// Synchronous on promotion: a task would leave a blank frame before AVPlayerLayer draws.
    func preview(url: URL) -> UIImage? {
        cache.object(forKey: "\(url.lastPathComponent)@0" as NSString)
    }

    func frame(url: URL, seconds: Double) async -> UIImage? {
        // A word may start in the first tenth of a second. Keep it separate from frame zero.
        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        let key = "\(url.lastPathComponent)@\(time.value)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        if seconds == 0 { generator.requestedTimeToleranceAfter = .zero }
        guard let cut = try? await generator.image(at: time) else { return nil }
        let image = UIImage(cgImage: cut.image)
        cache.setObject(image, forKey: key)
        return image
    }
}
