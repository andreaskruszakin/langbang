import AVFoundation
import SwiftUI
import UIKit

/// An AVPlayerLayer. A portrait clip fills its frame and crops (`resizeAspectFill`); a landscape
/// clip passes `fill: false` and shows whole in its 16:9 frame (`resizeAspect`).
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var fill = true
    var pageID: String?

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        view.playerLayer.player = player
        if LaunchOptions.current.traceHaptics, let pageID {
            view.readiness = view.playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { layer, _ in
                guard layer.isReadyForDisplay else { return }
                Task { @MainActor in CardHapticTrace.shared.mark("display:\(pageID)") }
            }
        }
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: PlayerUIView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
        view.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }

    final class PlayerUIView: UIView {
        var readiness: NSKeyValueObservation?
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
