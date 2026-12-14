import AVFoundation
import OSLog
import QuartzCore
import SwiftUI

/// A bench for B v5's glass and spill, opened instead of the app with `-spillLab` (and
/// `-spillLab 0.5` to open the big preview at that progress). It shows the smear on a bundled clip's
/// frame at 0, 0.5 and 1, a big preview with every value on a slider, a button that plays the cut at
/// the feed's timing and logs its frame rate (`-spillLabPlay` plays it by itself), and the spill on
/// 美味しい (`-spillLabWord` opens on it). Not part of any user flow.
struct SpillLab: View {
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-spillLab") }

    @State private var frame: UIImage?
    @State private var source = ""
    @State private var style = SpillStyle.feed
    @State private var progress = SpillLab.startProgress
    @State private var length: CGFloat = 70
    @State private var run = 1.0
    @State private var rate = FrameRate()
    @State private var lastCut = ""

    private static let clip = "real-13"
    private static let stage = CGSize(width: 360, height: 640)

    private static var startProgress: Double {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-spillLab"), i + 1 < args.count else { return 0.5 }
        return Double(args[i + 1]) ?? 0.5
    }

    var body: some View {
        ScrollViewReader { scroll in
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Glass on the cut between clips").font(.headline)
                HStack(spacing: 8) {
                    ForEach([0.0, 0.5, 1.0], id: \.self) { p in
                        VStack(spacing: 6) {
                            stage(p, scale: 1 / 3.2)
                            Text(p == 0 ? "Still" : p == 1 ? "Full smear" : "Halfway")
                                .font(.caption).foregroundStyle(LBColor.textMuted)
                        }
                    }
                }
                Text(source).font(.caption).foregroundStyle(LBColor.textMuted)

                stage(progress, scale: 1).frame(maxWidth: .infinity)
                Button("Play the cut") { playCut() }
                    .buttonStyle(.borderedProminent).tint(LBColor.accent)
                if !lastCut.isEmpty {
                    Text(lastCut).font(.caption).foregroundStyle(LBColor.textMuted).monospacedDigit()
                }
                sliders

                Text("The word's spill").font(.headline).padding(.top, 12).id("word")
                VStack(spacing: 0) {
                    Text("美味しい")
                        .font(.system(size: 54, weight: .black))
                        .foregroundStyle(.white)
                        .spill(length: length, run: run, style: style)
                    Text("delicious")
                        .font(.title3).foregroundStyle(LBColor.textMuted)
                        .padding(.top, length * 0.45)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                row("Run length", $length, 0...160, "%.0f pt")
                row("Run", $run, 0...1, "%.2f")
                Button("Run it again") {
                    run = 0
                    withAnimation(.easeOut(duration: 0.9)) { run = 1 }
                }
            }
            .padding(16)
            .foregroundStyle(.white)
        }
        .onAppear {
            // `-spillLabWord` opens the lab on the word, for its still.
            if ProcessInfo.processInfo.arguments.contains("-spillLabWord") { scroll.scrollTo("word", anchor: .top) }
        }
        }
        .background(LBColor.ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            await Spill.warmUp()
            await loadFrame()
            // `-spillLabPlay` plays the cut three times on its own, for a frame rate read off the log.
            guard ProcessInfo.processInfo.arguments.contains("-spillLabPlay") else { return }
            for _ in 0..<3 {
                try? await Task.sleep(for: .seconds(1))
                playCut()
            }
        }
    }

    /// The clip's frame at the feed's size, smeared, then scaled to fit, so a thumbnail shows the
    /// same smear the full screen would.
    private func stage(_ p: Double, scale: CGFloat) -> some View {
        Group {
            if let frame {
                Image(uiImage: frame).resizable().scaledToFill()
            } else {
                LBColor.inkRaised
            }
        }
        .frame(width: Self.stage.width, height: Self.stage.height)
        .clipped()
        .glassSmear(progress: p, style: style)
        .clipShape(RoundedRectangle(cornerRadius: 24 / scale, style: .continuous))
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: Self.stage.width * scale, height: Self.stage.height * scale, alignment: .topLeading)
    }

    private var sliders: some View {
        VStack(spacing: 10) {
            row("Progress", $progress, 0...1, "%.2f")
            row("Ribs", $style.ribs, 0...60, "%.0f")
            row("Rib bend", $style.refract, 0...30, "%.0f pt")
            row("Blur", $style.blur, 0...80, "%.0f pt")
            row("Red and blue apart", $style.disperse, 0...24, "%.0f pt")
            row("Light on the ribs", $style.sheen, 0...0.4, "%.2f")
            row("Red and blue strength", $style.tint, 0...1, "%.2f")
        }
    }

    private func row<V: BinaryFloatingPoint>(_ label: String, _ value: Binding<V>, _ range: ClosedRange<V>,
                                             _ format: String) -> some View where V.Stride: BinaryFloatingPoint {
        HStack {
            Text(label).font(.subheadline).frame(width: 150, alignment: .leading)
            Slider(value: value, in: range).tint(LBColor.accent)
            Text(String(format: format, Double(value.wrappedValue)))
                .font(.caption).monospacedDigit().frame(width: 52, alignment: .trailing)
        }
    }

    /// The feed's timing: out over 200ms, back over 360ms. Counts the frames drawn while it runs.
    private func playCut() {
        rate.start()
        progress = 0
        withAnimation(.easeIn(duration: 0.2)) { progress = 1 } completion: {
            withAnimation(.easeOut(duration: 0.36)) { progress = 0 } completion: {
                lastCut = rate.stop()
            }
        }
    }

    /// Plays the clip muted and grabs a frame from the player with `FrameGrab`, the path the feed
    /// takes. A simulator with no audio device never starts playback, so after a second the lab reads
    /// the frame straight from the file instead and says so.
    private func loadFrame() async {
        guard let url = Bundle.main.url(forResource: Self.clip, withExtension: "mp4") else {
            source = "\(Self.clip).mp4 is not in the bundle"
            return
        }
        let player = AVPlayer(url: url)
        player.isMuted = true
        let grab = FrameGrab()
        grab.attach(to: player.currentItem)
        await player.seek(to: CMTime(seconds: 2.2, preferredTimescale: 600))
        player.play()
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(50))
            if let still = grab.still(of: player) {
                player.pause()
                frame = still
                source = "Frame from the player (FrameGrab), \(Self.clip) at \(String(format: "%.1f", player.currentTime().seconds))s"
                return
            }
        }
        player.pause()
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        if let image = try? await generator.image(at: CMTime(seconds: 2.2, preferredTimescale: 600)).image {
            frame = UIImage(cgImage: image)
            source = "Frame from the file: the player gave none here, \(Self.clip) at 2.2s"
        }
    }
}

/// Counts display frames between `start` and `stop`, for the lab's frame rate line.
@MainActor
private final class FrameRate {
    private var link: CADisplayLink?
    private var frames = 0
    private var began: CFTimeInterval = 0
    private var longest: CFTimeInterval = 0
    private var last: CFTimeInterval = 0

    func start() {
        link?.invalidate()
        frames = 0
        longest = 0
        began = CACurrentMediaTime()
        last = began
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        frames += 1
        longest = max(longest, link.timestamp - last)
        last = link.timestamp
    }

    func stop() -> String {
        link?.invalidate()
        link = nil
        let seconds = CACurrentMediaTime() - began
        let fps = Double(frames) / max(seconds, 0.001)
        let line = String(format: "Last cut: %d frames in %.0f ms, %.0f fps, longest frame %.1f ms",
                          frames, seconds * 1000, fps, longest * 1000)
        Logger(subsystem: "LangBang", category: "SpillLab").notice("\(line, privacy: .public)")
        return line
    }
}
