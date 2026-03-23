import CoreMotion
import Observation
import SwiftUI
import UIKit

/// Adds a lightweight holographic tilt and moving highlight for reward cards.
struct RewardCardHolographicModifier: ViewModifier {
    let highlight: Color
    let cornerRadius: CGFloat
    let isEnabled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var motion = RewardCardDeviceMotionTracker()

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    holographicHighlight(in: geometry.size)
                }
                .allowsHitTesting(false)
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .rotation3DEffect(
                .degrees(motion.verticalTilt),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.65
            )
            .rotation3DEffect(
                .degrees(-motion.horizontalTilt),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.65
            )
            .onAppear {
                updateMotionTracking()
            }
            .onDisappear {
                motion.stop()
            }
            .onChange(of: isEnabled) {
                updateMotionTracking()
            }
            .onChange(of: reduceMotion) {
                updateMotionTracking()
            }
    }

    // MARK: - Highlight

    @ViewBuilder
    private func holographicHighlight(in size: CGSize) -> some View {
        let intensity = min(
            sqrt((motion.verticalTilt * motion.verticalTilt) + (motion.horizontalTilt * motion.horizontalTilt)) / 18,
            1
        )
        let horizontalOffset = motion.horizontalTilt * 10
        let verticalOffset = motion.verticalTilt * 10

        ZStack {
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            .white.opacity(0.26),
                            highlight.opacity(0.16),
                            .clear
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: max(size.width, size.height) * 0.58
                    )
                )
                .frame(
                    width: size.width * 0.96,
                    height: size.height * 0.92
                )
                .blur(radius: 44)
                .offset(x: horizontalOffset, y: verticalOffset)
                .opacity(0.12 + (intensity * 0.46))

            LinearGradient(
                colors: [
                    .clear,
                    highlight.opacity(0.10),
                    .white.opacity(0.22),
                    highlight.opacity(0.14),
                    .clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .frame(
                width: size.width * 1.55,
                height: size.height * 1.35
            )
            .rotationEffect(.degrees(22 + (motion.horizontalTilt * 1.6)))
            .offset(x: horizontalOffset * 0.8, y: verticalOffset * 0.5)
            .blur(radius: 10)
            .blendMode(.screen)
            .opacity(0.10 + (intensity * 0.34))
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Motion

    private func updateMotionTracking() {
        guard isEnabled, !reduceMotion else {
            motion.stop()
            return
        }

        motion.start()
    }
}

/// Tracks device tilt for the holographic card effect.
@MainActor
@Observable
final class RewardCardDeviceMotionTracker {
    private let motionManager = CMMotionManager()
    private let baseVerticalTiltLimit = 18.0
    private let baseHorizontalTiltLimit = 14.0
    private let verticalSensitivity = 62.0
    private let horizontalSensitivity = 54.0
    private let smoothing = 0.22

    private(set) var verticalTilt: Double = 0
    private(set) var horizontalTilt: Double = 0
    private var isRunning = false
    private var baselineGravity: CGVector?

    func start() {
        guard !isRunning else { return }
        guard motionManager.isDeviceMotionAvailable else { return }
        guard !ProcessInfo.processInfo.environment.keys.contains("XCODE_RUNNING_FOR_PREVIEWS") else { return }

        UIDevice.current.beginGeneratingDeviceOrientationNotifications()

        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.consume(motion.gravity, orientation: UIDevice.current.orientation)
        }

        isRunning = true
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
        isRunning = false
        baselineGravity = nil

        withAnimation(.easeOut(duration: 0.35)) {
            verticalTilt = 0
            horizontalTilt = 0
        }
    }

    // MARK: - Mapping

    private func consume(_ gravity: CMAcceleration, orientation: UIDeviceOrientation) {
        let mapped = mappedGravity(from: gravity, orientation: orientation)
        if baselineGravity == nil {
            baselineGravity = mapped
        }

        let baseline = baselineGravity ?? .zero
        let relativeDx = mapped.dx - baseline.dx
        let relativeDy = mapped.dy - baseline.dy

        let targetVertical = clamp(
            -relativeDy * verticalSensitivity,
            min: -baseVerticalTiltLimit,
            max: baseVerticalTiltLimit
        )
        let targetHorizontal = clamp(
            relativeDx * horizontalSensitivity,
            min: -baseHorizontalTiltLimit,
            max: baseHorizontalTiltLimit
        )

        verticalTilt += (targetVertical - verticalTilt) * smoothing
        horizontalTilt += (targetHorizontal - horizontalTilt) * smoothing
    }

    private func mappedGravity(from gravity: CMAcceleration, orientation: UIDeviceOrientation) -> CGVector {
        switch orientation {
        case .portrait:
            return CGVector(dx: gravity.x, dy: gravity.y)
        case .portraitUpsideDown:
            return CGVector(dx: -gravity.x, dy: -gravity.y)
        case .landscapeLeft:
            return CGVector(dx: -gravity.y, dy: gravity.x)
        case .landscapeRight:
            return CGVector(dx: gravity.y, dy: -gravity.x)
        default:
            return CGVector(dx: gravity.x, dy: gravity.y)
        }
    }

    private func clamp(_ value: Double, min lowerBound: Double, max upperBound: Double) -> Double {
        Swift.max(lowerBound, Swift.min(upperBound, value))
    }
}

extension View {
    func rewardCardHolographicTilt(
        highlight: Color,
        cornerRadius: CGFloat,
        isEnabled: Bool = true
    ) -> some View {
        modifier(
            RewardCardHolographicModifier(
                highlight: highlight,
                cornerRadius: cornerRadius,
                isEnabled: isEnabled
            )
        )
    }
}
