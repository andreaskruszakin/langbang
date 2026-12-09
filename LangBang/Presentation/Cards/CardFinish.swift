import CoreMotion
import Observation
import SwiftUI

/// Draws a card's earned finish on its flat face with the shaders in `CardFinish.metal`: paper grain
/// on Common, a sheen on Rare, a holo band on Epic and gold foil on Legendary. Put it before any
/// `rotation3DEffect`, so the finish lands on the flat face and turns with it.
/// `face.cardFinish(.epic, tilt: tilt)`
struct CardFinish: ViewModifier {
    let status: CardStatus
    let tilt: CGPoint
    /// The mock's foil strength dial, 70%; Legendary's gold prints at full strength.
    static let strength: Float = 0.7
    /// Where the light sits on a card that holds still: off centre, like a card photographed under a
    /// lamp. Small cards, Low Power Mode and Reduce Motion use it.
    static let stillTilt = CGPoint(x: 0.25, y: -0.2)

    func body(content: Content) -> some View {
        let function = status.shader
        let (x, y) = (Float(tilt.x), Float(tilt.y))
        let strength = status == .legendary ? 1 : Self.strength
        return content.visualEffect { view, proxy in
            var shader = Shader(function: function, arguments: [.float2(proxy.size), .float2(x, y), .float(strength)])
            shader.dithersColor = true
            return view.colorEffect(shader)
        }
    }

    /// Compiles the four finishes at launch, so the first Legendary doesn't stall a frame.
    static func warmUp() async {
        for status in CardStatus.allCases {
            let shader = Shader(function: status.shader, arguments: [.float2(1, 1), .float2(0, 0), .float(0)])
            try? await shader.compile(as: .colorEffect)
        }
    }
}

extension View {
    func cardFinish(_ status: CardStatus, tilt: CGPoint) -> some View {
        modifier(CardFinish(status: status, tilt: tilt))
    }
}

private extension CardStatus {
    var shader: ShaderFunction {
        switch self {
        case .common: ShaderLibrary.cardPaper
        case .rare: ShaderLibrary.sheen
        case .epic: ShaderLibrary.holo
        case .legendary: ShaderLibrary.goldFoil
        }
    }
}

/// The phone's tilt for the large card's sway and foil, -1...1 per axis from how the phone is held:
/// x grows as it rolls right, y as its top tips away. A card calls `start()` while it has the stage
/// and `stop()` when it leaves. Without motion hardware (the simulator) `isLive` stays false and the
/// card sways by itself, as a phone does in a hand. Low Power Mode and serious heat turn it off.
@Observable
final class TiltSource {
    static let shared = TiltSource()
    private(set) var value = CGPoint.zero
    private(set) var isLive = false
    /// False in Low Power Mode or at serious heat: cards then hold the still light.
    private(set) var allowed = TiltSource.systemAllows

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var rest: SIMD2<Double>?
    @ObservationIgnored private var smooth = SIMD2<Double>.zero
    @ObservationIgnored private var last: TimeInterval?
    @ObservationIgnored private var watchers: [NSObjectProtocol] = []
    /// 20 degrees from rest is full range. The reading follows the hand in 0.08s; rest follows the
    /// hand in 2.5s, so the light drifts back to the middle when the hand stops.
    private let reach = 20.0 * .pi / 180, follow = 0.08, settle = 2.5

    private init() {
        let center = NotificationCenter.default
        for name in [Notification.Name.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification] {
            watchers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.recheck() }
            })
        }
    }

    private static var systemAllows: Bool {
        let info = ProcessInfo.processInfo
        return !info.isLowPowerModeEnabled && info.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue
    }

    func start() {
        users += 1
        if users == 1 { resume() }
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { pause() }
    }

    private func recheck() {
        allowed = Self.systemAllows
        allowed ? resume() : pause()
    }

    private func resume() {
        guard allowed, users > 0, manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated { self?.take(motion) }
        }
        isLive = true
    }

    private func pause() {
        manager.stopDeviceMotionUpdates()
        isLive = false
        (rest, last, smooth) = (nil, nil, .zero)
        value = .zero
    }

    private func take(_ motion: CMDeviceMotion) {
        let g = motion.gravity
        // Roll side to side, and pitch from upright toward lying flat.
        let angles = SIMD2(asin(max(-1, min(1, g.x))), atan2(-g.z, -g.y))
        let dt = last.map { motion.timestamp - $0 } ?? 0
        last = motion.timestamp
        var rest = self.rest ?? angles
        rest += (angles - rest) * (1 - exp(-dt / settle))
        self.rest = rest
        let target = ((angles - rest) / reach).clamped(lowerBound: SIMD2(repeating: -1), upperBound: SIMD2(repeating: 1))
        smooth += (target - smooth) * (1 - exp(-dt / follow))
        // Changes too small to see are dropped, so a phone lying still doesn't redraw the card.
        if abs(smooth.x - value.x) > 0.002 || abs(smooth.y - value.y) > 0.002 {
            value = CGPoint(x: smooth.x, y: smooth.y)
        }
    }
}

/// Reads the tilt a large card should show right now: the phone's, the slow sway of a hand when
/// there is no motion hardware, or the still light under Reduce Motion and Low Power Mode.
struct TiltReader<Content: View>: View {
    var active = true
    @ViewBuilder let content: (CGPoint) -> Content
    @Environment(\.cardsStill) private var reduceMotion
    private let source = TiltSource.shared

    var body: some View {
        let still = reduceMotion || !source.allowed || !active
        Group {
            if still {
                content(CardFinish.stillTilt)
            } else if source.isLive {
                content(source.value)
            } else if LaunchOptions.current.traceHaptics {
                // The UI tests run on a simulator with no motion: a card that never stops swaying
                // keeps the app from going idle, and every query waits on that.
                content(CardFinish.stillTilt)
            } else {
                TimelineView(.animation) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    // The mock's hand: half the sway side to side, a third of it up and down.
                    content(CGPoint(x: sin(t / 1.1) * 0.5, y: cos(t / 1.5) * 0.3))
                }
            }
        }
        .onAppear { if active { source.start() } }
        .onDisappear { if active { source.stop() } }
    }
}
