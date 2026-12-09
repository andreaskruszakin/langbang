import AVFoundation
import Observation

/// Plays one clip: once with autoplay on, then tells the feed; twice with it off, then waits.
/// Publishes the playhead so subtitles can light the spoken word, remembers how far the learner got
/// (for the 80% rule), and can play a short snippet for a card or the dictionary.
@Observable
final class ClipPlayer {
    let player: AVPlayer
    private(set) var time: Double = 0
    private(set) var isPlaying = false
    /// Played up to its plays limit and stopped. Replay in the More sheet starts it again.
    private(set) var isWaiting = false
    private(set) var isSlow = false
    /// Paused by a tap on the video, as opposed to by a card or a scroll.
    private(set) var userPaused = false
    /// The furthest the playhead got since the last restart, in seconds. A full play counts as the
    /// whole duration.
    private(set) var furthest: Double = 0
    /// Called when the clip stops after its plays: the feed moves on when autoplay is on.
    @ObservationIgnored var onFinish: (() -> Void)?

    private var plays = 0
    private var playsBeforeStop = 2
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var snippetObserver: Any?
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
        clearSnippet()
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

    /// Starts the sentence again from the top, with a fresh count of plays: one when the feed moves
    /// on by itself, two when it waits.
    func restart(slow: Bool = false, plays limit: Int = 2) {
        plays = 0
        playsBeforeStop = limit
        isSlow = slow
        time = 0
        furthest = 0
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        play()
    }

    /// Plays `from`..`to` once and pauses. Used by the card's "play clip" button.
    func playSnippet(from: Double, to: Double) {
        clearSnippet()
        isSlow = false
        player.seek(to: CMTime(seconds: max(0, from), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        player.playImmediately(atRate: 1)
        isPlaying = true
        snippetObserver = player.addBoundaryTimeObserver(forTimes: [NSValue(time: CMTime(seconds: to, preferredTimescale: 600))],
                                                         queue: .main) { [weak self] in
            MainActor.assumeIsolated {
                self?.pause()
                self?.clearSnippet()
            }
        }
    }

    /// Seeks and holds a frame, for deterministic stills.
    func freeze(at seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        time = seconds
        pause()
    }

    private func clearSnippet() {
        if let snippetObserver { player.removeTimeObserver(snippetObserver) }
        snippetObserver = nil
    }

    private func handleEnd() {
        guard snippetObserver == nil else { return }
        plays += 1
        isSlow = false
        furthest = max(furthest, player.currentItem?.duration.seconds ?? furthest)
        if plays < playsBeforeStop {
            player.seek(to: .zero)
            play()
        } else {
            isPlaying = false
            isWaiting = true
            onFinish?()
        }
    }
}
