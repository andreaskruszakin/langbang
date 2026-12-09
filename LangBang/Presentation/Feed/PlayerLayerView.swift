import AVFoundation
import SwiftUI
import UIKit

/// An AVPlayerLayer. A portrait clip fills its frame and crops (`resizeAspectFill`); a landscape
/// clip passes `fill: false` and shows whole in its 16:9 frame (`resizeAspect`).
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var fill = true

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        view.playerLayer.player = player
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: PlayerUIView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
        view.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }

    final class PlayerUIView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
