import SwiftUI
import PlaySDK

extension Gradients.UIKit {
    // Registered from play
    static var registeredFoundations: [String: PlayGradient] = [
        "3e496257c8221avKRSC": linear,
    ]

    public static let linear: PlayGradient = .init(type: .axial, colors: [UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0), UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0)], locations: [0, 1], startPoint: .init(x: 0.5, y: 0.0), endPoint: .init(x: 0.5, y: 1.0), scale: 100.0, rotation: 360.0)
}

extension Gradients.SwiftUI { 
    public static let linear: some View = _Gradient(UIK.Gradients.linear)
}

struct _Gradient: UIViewRepresentable {
    let info: PlayGradient
    public init(_ gradient: PlayGradient) {
        info = gradient
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        info.applyTo(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) { }
}
