import AVFoundation
import CoreImage
import UIKit

/// Takes a still of what an `AVPlayer` shows right now. SwiftUI shaders can't sample an
/// `AVPlayerLayer`, so the cut between clips grabs the outgoing frame here and runs `glassSmear`
/// on the still while the next clip comes in under it.
///
/// Attach it to the item when the item starts (a video output added late has no frames until the
/// next one decodes), then call `still(of:)` at the cut:
///
///     let grab = FrameGrab()
///     grab.attach(to: player.currentItem)
///     …
///     outgoing = grab.still(of: player)
@MainActor
final class FrameGrab {
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    private weak var item: AVPlayerItem?
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Moves the output to `item`, leaving the item it was on. Nil detaches.
    func attach(to item: AVPlayerItem?) {
        guard item !== self.item else { return }
        self.item?.remove(output)
        self.item = item
        item?.add(output)
    }

    /// The frame on screen at the player's current time, or nil when none has decoded yet.
    func still(of player: AVPlayer) -> UIImage? {
        if player.currentItem !== item { attach(to: player.currentItem) }
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        let at = time.isValid && time.seconds > 0 ? time : player.currentTime()
        guard let buffer = output.copyPixelBuffer(forItemTime: at, itemTimeForDisplay: nil) else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        guard let cg = Self.context.createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
