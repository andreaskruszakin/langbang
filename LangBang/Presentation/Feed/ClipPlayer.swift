import AVFoundation
import Observation

/// Plays one clip: over and over until the learner swipes on, or once with hands-free on, then tells
/// the feed. Publishes the playhead so subtitles can light the spoken word, remembers how far the
/// learner got (for the 80% rule).
@Observable
final class ClipPlayer {
    let player: AVPlayer
    private(set) var time: Double = 0
    private(set) var isPlaying = false
    /// Played once with `repeats` off and stopped. Replay in the More sheet starts it again.
    private(set) var isWaiting = false
    private(set) var isSlow = false
    /// Paused by a tap on the video, as opposed to by a card or a scroll.
    private(set) var userPaused = false
    /// The furthest the playhead got since the last restart, in seconds. A full play counts as the
    /// whole duration.
    private(set) var furthest: Double = 0
    /// Called when the clip stops at its end with `repeats` off: the feed moves on.
    @ObservationIgnored var onFinish: (() -> Void)?
    /// Starts the clip over at its end instead of stopping. The feed sets it from hands-free.
    @ObservationIgnored var repeats = true
    /// Called once, the first time the playhead passes `markShare` of the clip's length, so a clip
    /// that keeps repeating counts as watched the moment it has earned it.
    @ObservationIgnored var onMark: (() -> Void)?
    @ObservationIgnored var markShare = StudyRules.countShare
    @ObservationIgnored private var marked = false
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    init(url: URL, muted: Bool) {
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .spectral
        player = AVPlayer(playerItem: item)
        player.actionAtItemEnd = .pause
        player.isMuted = muted
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.time = time.seconds
                self.furthest = max(self.furthest, time.seconds)
                self.checkMark()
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

    func play() {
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

    /// Starts the sentence again from the top: repeating until a swipe, or once when the feed moves
    /// on by itself.
    func restart(slow: Bool = false, repeats: Bool = true) {
        self.repeats = repeats
        marked = false
        isSlow = slow
        time = 0
        furthest = 0
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        play()
    }

    /// Seeks and holds a frame, for deterministic stills.
    func freeze(at seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        time = seconds
        pause()
    }

    private func checkMark() {
        guard !marked, isPlaying, let duration = player.currentItem?.duration.seconds,
              duration.isFinite, duration > 0, furthest >= duration * markShare else { return }
        marked = true
        onMark?()
    }

    private func handleEnd() {
        isSlow = false
        furthest = max(furthest, player.currentItem?.duration.seconds ?? furthest)
        checkMark()
        if repeats {
            player.seek(to: .zero)
            play()
        } else {
            isPlaying = false
            isWaiting = true
            onFinish?()
        }
    }
}
