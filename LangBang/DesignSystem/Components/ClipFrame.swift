import AVFoundation
import SwiftUI
import UIKit

/// One still from a clip, for the art on a word card: the frame where the word is said. Frames are
/// cut once with AVAssetImageGenerator and kept in memory, so a grid of two hundred cards cuts each
/// frame a single time.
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

    func frame(url: URL, seconds: Double) async -> UIImage? {
        let key = "\(url.lastPathComponent)@\(Int(seconds * 10))" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        guard let cut = try? await generator.image(at: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
        else { return nil }
        let image = UIImage(cgImage: cut.image)
        cache.setObject(image, forKey: key)
        return image
    }
}
