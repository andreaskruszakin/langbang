import AVFoundation
import Observation
import UIKit

/// Plays one clip: over and over until the learner swipes on, or `plays` times with hands-free on,
/// then tells the feed. Publishes the playhead so subtitles can light the spoken word, remembers how far the
/// learner got (for the 80% rule).
@Observable
final class ClipPlayer {
    let player: AVPlayer
    private(set) var time: Double = 0
    private(set) var isPlaying = false
    /// The last pass ended. Replay starts it again.
    private(set) var isWaiting = false
    private(set) var isSlow = false
    /// Paused by a tap on the video, as opposed to by a card or a scroll.
    private(set) var userPaused = false
    /// A finger is on the progress line. The playhead follows it and the clip holds still.
    private(set) var isScrubbing = false
    @ObservationIgnored private var playsAfterScrub = false
    /// A seek across unwatched footage must not earn credit, even on a one-second clip.
    @ObservationIgnored private var skippedAhead = false
    /// The furthest the playhead got since the last restart, in seconds. A full play counts as the
    /// whole duration.
    private(set) var furthest: Double = 0
    /// Called when the clip stops at its end with `repeats` off: the feed moves on.
    @ObservationIgnored var onFinish: (() -> Void)?
    /// Starts the clip over at its end instead of stopping. The feed sets it from hands-free.
    @ObservationIgnored var repeats = true {
        didSet { if oldValue && !repeats { playsLeft = plays } }
    }
    /// How many times the clip plays before it stops and tells the feed, when `repeats` is off.
    @ObservationIgnored var plays = 1
    @ObservationIgnored private var playsLeft = 1
    /// Called once, the first time the playhead passes `markShare` of the clip's length, so a clip
    /// that keeps repeating counts as watched the moment it has earned it.
    @ObservationIgnored var onMark: (() -> Void)?
    @ObservationIgnored var markShare = StudyRules.countShare
    @ObservationIgnored private var marked = false
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    /// Grabs the frame on screen for the glass smear on the cut: a shader can't read the player.
    @ObservationIgnored private let grab = FrameGrab()
    @ObservationIgnored private var cutStill: UIImage?
    @ObservationIgnored private var lastFrame: UIImage?
    @ObservationIgnored private var cuedAtStart = true

    init(url: URL, muted: Bool) {
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .spectral
        player = AVPlayer(playerItem: item)
        player.actionAtItemEnd = .pause
        player.isMuted = muted
        grab.attach(to: item)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, !self.isScrubbing else { return }
                if self.isPlaying && !self.skippedAhead { self.furthest = max(self.furthest, time.seconds) }
                self.time = time.seconds
                self.checkMark()
                // At the end notification the video output can already be past the
                // final sample. Keep one decoded frame from the last hands-free pass.
                if self.isPlaying, !self.repeats, self.playsLeft == 1, self.onMark != nil,
                   self.lastFrame == nil, let duration = self.player.currentItem?.duration.seconds,
                   duration.isFinite, duration - time.seconds < 0.08 {
                    self.lastFrame = self.grab.still(of: self.player)
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                                                             object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleEnd() }
        }
    }

    deinit {
        MainActor.assumeIsolated {
            if let timeObserver { player.removeTimeObserver(timeObserver) }
            if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
            player.pause()
        }
    }

    /// The frame a cut smears: grabbed once when the cut starts (`cutting` turns true) and kept for
    /// the whole cut, so the glass bends one still rather than a new grab every frame. Nil when no
    /// frame has decoded yet; the card then moves without the smear.
    func stillForCut(_ cutting: Bool) -> UIImage? {
        guard cutting else { cutStill = nil; return nil }
        if cutStill == nil { cutStill = grab.still(of: player) ?? lastFrame }
        return cutStill
    }

    func play() {
        cuedAtStart = false
        userPaused = false
        isWaiting = false
        player.playImmediately(atRate: isSlow ? 0.75 : 1)
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func togglePlay() {
        if isPlaying { pause() } else { play() }
        userPaused = !isPlaying
    }

    /// A fresh player's first frame is already on its layer. Seek only when returning
    /// to a used player, for example after a downward swipe or a replay.
    func cueForPreview() {
        guard !cuedAtStart else { return }
        time = 0
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        cuedAtStart = true
    }

    /// Starts the sentence again from the top: repeating until a swipe, or once when the feed moves
    /// on by itself.
    func restart(slow: Bool = false, repeats: Bool = true) {
        lastFrame = nil
        self.repeats = repeats
        playsLeft = plays
        marked = false
        isSlow = slow
        time = 0
        furthest = 0
        skippedAhead = false
        cueForPreview()
        play()
    }

    /// Plays at 0.75 or back at full speed from where the playhead is, without starting over.
    func setSlow(_ slow: Bool) {
        isSlow = slow
        if isPlaying { player.rate = slow ? 0.75 : 1 }
    }

    /// Moves the playhead to a share of the clip under the learner's finger. The clip holds still
    /// while the finger is down and plays on from there when it lifts, if it was playing.
    func scrub(to share: Double) {
        guard let duration = player.currentItem?.duration.seconds, duration.isFinite, duration > 0 else { return }
        cuedAtStart = false
        if !isScrubbing {
            isScrubbing = true
            playsAfterScrub = isPlaying
            player.pause()
        }
        let seconds = min(max(share, 0), 1) * duration
        skippedAhead = seconds > furthest
        time = seconds
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func endScrub() {
        guard isScrubbing else { return }
        isScrubbing = false
        if playsAfterScrub { play() }
    }

    /// Seeks and holds a frame, for deterministic stills.
    func freeze(at seconds: Double) {
        cuedAtStart = false
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        time = seconds
        skippedAhead = seconds > furthest
        pause()
    }

    private func checkMark() {
        guard !marked, isPlaying, let duration = player.currentItem?.duration.seconds,
              duration.isFinite, duration > 0, furthest >= duration * markShare else { return }
        marked = true
        onMark?()
    }

    private func handleEnd() {
        guard isPlaying, !isScrubbing else { return }
        if !skippedAhead { furthest = max(furthest, player.currentItem?.duration.seconds ?? furthest) }
        checkMark()
        if repeats || playsLeft > 1 {
            if !repeats { playsLeft -= 1 }
            skippedAhead = false
            player.seek(to: .zero)
            time = 0
            play()
        } else {
            isPlaying = false
            isWaiting = true
            onFinish?()
        }
    }
}
