import AVFoundation
import Foundation
import Observation

/// A spoken conversation with Bang, the ElevenLabs agent that practises the words the learner is still learning.
///
/// The agent is public, so the app only needs its ID: no key ever ships in the bundle. Audio runs both
/// ways as 16 kHz mono PCM16 over one WebSocket. The mic streams while the session is live, the agent's
/// reply plays through a player node. `level` (0...1) follows the learner's voice, and `heardNow()`
/// gives Bang's loudness and mouth shape at the moment they come out of the speaker.
@Observable
final class Conversation {
    enum Phase: Equatable {
        case idle, connecting, listening, speaking
        case failed(String)
    }

    static let agentID = "agent_7601m9bgd43kfrbb7g9xg21am35q"

    private(set) var phase: Phase = .idle
    /// One turn of the call, as text: what Bang said, or what the learner said as the agent heard it.
    struct Line: Identifiable, Equatable {
        let id: Int
        let fromBang: Bool
        var text: String
    }

    /// The call so far, oldest first, so the learner can read back what both of them said.
    private(set) var lines: [Line] = []
    /// Loudness of the learner's voice while listening, smoothed for the character.
    private(set) var level: Double = 0
    /// Bang's speech on the audio player's clock: loudness and mouth shapes per chunk.
    private var lipSync = LipSync()

    var isLive: Bool {
        switch phase {
        case .connecting, .listening, .speaking: true
        default: false
        }
    }

    private var socket: URLSessionWebSocketTask?
    private let audio = ConversationAudio()
    private var pendingChunks = 0
    @ObservationIgnored private var interruptions: NSObjectProtocol?

    init() {
        // A phone call or Siri takes the audio away mid-call: end the call cleanly, rather than
        // leave Bang on "Your turn" with a mic that no longer hears anything.
        interruptions = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            MainActor.assumeIsolated {
                guard let self, self.isLive else { return }
                self.stop()
                self.phase = .failed("The call was cut off. Try again.")
            }
        }
    }

    deinit {
        if let interruptions { NotificationCenter.default.removeObserver(interruptions) }
    }

    /// Opens the session. The three variables fill the agent prompt's placeholders.
    func start(level: String, savedWords: String, firstLine: String) async {
        guard !isLive else { return }
        lines = []
        phase = .connecting

        guard await AVAudioApplication.requestRecordPermission() else {
            phase = .failed("LangBang needs the microphone to talk. Turn it on in Settings.")
            return
        }

        let url = URL(string: "wss://api.elevenlabs.io/v1/convai/conversation?agent_id=\(Self.agentID)")!
        let socket = URLSession.shared.webSocketTask(with: url)
        self.socket = socket
        socket.resume()

        let start: [String: Any] = [
            "type": "conversation_initiation_client_data",
            "dynamic_variables": ["level": level, "saved_words": savedWords, "first_line": firstLine],
        ]
        send(start)

        let owner = WeakOwner(self)
        do {
            try audio.start(
                onMic: { chunk, loudness in
                    Task { @MainActor in owner.value?.micChunk(chunk, loudness: loudness) }
                },
                onPlayed: { generation in
                    Task { @MainActor in owner.value?.chunkPlayed(generation) }
                })
        } catch {
            stop()
            phase = .failed("The microphone would not start. Check that no other app is using it, then try again.")
            return
        }
        receive()
        // A call that never connects would sit on "Calling Bang" for good.
        let attempt = socket
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(12))
            guard let self = owner.value, self.socket === attempt, self.phase == .connecting else { return }
            self.stop()
            self.phase = .failed("Bang didn't pick up. Check your connection and try again.")
        }
    }

    func stop() {
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        audio.stop()
        pendingChunks = 0
        lipSync.clear()
        level = 0
        phase = .idle
    }

    /// Bang's voice as it comes out of the speaker right now; nil unless he is talking. Read every
    /// frame by the character, from the player's own clock, because a reply arrives much faster
    /// than it plays.
    func heardNow() -> LipSync.Sample? {
        guard phase == .speaking, let t = audio.heard else { return nil }
        return lipSync.sample(at: t)
    }

    // MARK: Events

    private func micChunk(_ chunk: Data, loudness: Double) {
        guard socket != nil else { return }
        send(["user_audio_chunk": chunk.base64EncodedString()])
        if phase == .listening { level = smoothed(loudness) }
    }

    /// A chunk finished playing. Chunks dropped by an interruption report too, from an older
    /// generation, and don't count, or Bang would go quiet in the middle of his next line.
    private func chunkPlayed(_ generation: Int) {
        guard generation == audio.generation else { return }
        pendingChunks = max(0, pendingChunks - 1)
        if pendingChunks == 0, phase == .speaking { phase = .listening }
    }

    private func receive() {
        let owner = WeakOwner(self)
        socket?.receive { result in
            Task { @MainActor in
                guard let self = owner.value, self.socket != nil else { return }
                switch result {
                case .success(.string(let text)):
                    self.handle(text)
                    self.receive()
                case .success:
                    self.receive()
                case .failure:
                    guard self.isLive else { return }
                    // The agent ends a call by closing the socket normally: back to the start.
                    let hungUp = self.socket?.closeCode == .normalClosure
                    self.stop()
                    if !hungUp { self.phase = .failed("The line dropped. Try again.") }
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let message = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let type = message["type"] as? String else { return }
        switch type {
        case "conversation_initiation_metadata":
            phase = .listening
        case "audio":
            guard let event = message["audio_event"] as? [String: Any],
                  let base64 = event["audio_base_64"] as? String,
                  let pcm = Data(base64Encoded: base64) else { return }
            pendingChunks += 1
            phase = .speaking
            level = 0
            let chunk = audio.play(pcm)
            lipSync.addLevels(chunk.levels, at: chunk.startsAt)
            if let alignment = event["alignment"] as? [String: Any],
               let chars = alignment["chars"] as? [String],
               let starts = alignment["char_start_times_ms"] as? [Double],
               let durations = alignment["char_durations_ms"] as? [Double] {
                lipSync.add(chars: chars, startsMs: starts, durationsMs: durations, at: chunk.startsAt)
            }
        case "agent_response":
            if let event = message["agent_response_event"] as? [String: Any],
               let line = event["agent_response"] as? String {
                add(line, fromBang: true)
            }
        case "agent_response_correction":
            // Talked over, Bang's line is cut back to what he actually got out.
            if let event = message["agent_response_correction_event"] as? [String: Any],
               let corrected = event["corrected_agent_response"] as? String,
               let last = lines.lastIndex(where: \.fromBang) {
                lines[last].text = corrected
            }
        case "user_transcript":
            if let event = message["user_transcription_event"] as? [String: Any],
               let line = event["user_transcript"] as? String {
                add(line, fromBang: false)
            }
        case "interruption":
            audio.interrupt()
            pendingChunks = 0
            lipSync.clear()
            phase = .listening
        case "ping":
            if let event = message["ping_event"] as? [String: Any], let id = event["event_id"] {
                send(["type": "pong", "event_id": id])
            }
        default:
            break
        }
    }

    private func add(_ text: String, fromBang: Bool) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        lines.append(Line(id: lines.count, fromBang: fromBang, text: text))
    }

    private func send(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        socket?.send(.string(text)) { _ in }
    }

    /// Rises fast and falls slowly, so Bang leans in on a syllable and settles between words.
    private func smoothed(_ target: Double) -> Double {
        let clamped = min(1, max(0, target))
        return clamped > level ? level + (clamped - level) * 0.6 : level + (clamped - level) * 0.15
    }
}

/// Lets audio-thread and socket callbacks reach the conversation without keeping it alive.
private final class WeakOwner: @unchecked Sendable {
    weak var value: Conversation?
    init(_ value: Conversation) { self.value = value }
}

/// The audio half of a conversation: mic in through a converter to 16 kHz PCM16, agent PCM16 out
/// through a player node. Runs off the main actor because the tap fires on the audio thread.
nonisolated final class ConversationAudio: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    /// Both directions run at this rate, as the agent's `pcm_16000` formats say.
    static let sampleRate = 16_000.0
    private let wire = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 1, interleaved: true)!
    private let playback = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

    private var onPlayed: (@Sendable (Int) -> Void)?
    /// Goes up on every interruption, so a chunk the interruption dropped can be told apart from
    /// one that played out. Main actor only.
    private(set) var generation = 0
    /// Where the audio scheduled so far ends, in seconds on the player's clock. Main actor only.
    private var queuedUntil: TimeInterval = 0
    /// The last loudness step, so the envelope carries across chunk boundaries.
    private var lastLevel = 0.0
    /// When the first chunk was scheduled, for when the player reports no render time.
    private var wallStart: Date?

    /// How far the player has rendered, in seconds since it started. Nil before the first render.
    private var playhead: TimeInterval? {
        guard let nodeTime = player.lastRenderTime, let time = player.playerTime(forNodeTime: nodeTime) else { return nil }
        return Double(time.sampleTime) / time.sampleRate
    }

    /// The player's clock at what is leaving the speaker now: rendering runs ahead by the output
    /// latency. The simulator's voice-processing output can run without ever reporting a render
    /// time, so then the wall clock since the first chunk stands in.
    var heard: TimeInterval? {
        if let playhead { return playhead - AVAudioSession.sharedInstance().outputLatency }
        return wallStart.map { Date.now.timeIntervalSince($0) }
    }

    /// The mic's callback for the call in progress; nil between calls.
    private var onMic: (@Sendable (Data, Double) -> Void)?
    private var configChanges: NSObjectProtocol?

    /// Starts the mic and the player for one call. Safe to call again after `stop()`.
    func start(onMic: @escaping @Sendable (Data, Double) -> Void, onPlayed: @escaping @Sendable (Int) -> Void) throws {
        self.onPlayed = onPlayed
        self.onMic = onMic
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        // Echo cancellation keeps Bang from hearing itself through the speaker. The simulator can refuse it.
        try? engine.inputNode.setVoiceProcessingEnabled(true)
        // A node attaches to an engine once.
        if player.engine == nil { engine.attach(player) }
        try run()
        // AirPods connecting, a headset pulled out or voice processing settling all change the
        // route mid-call, and the engine stops itself when they do. Start it again on the new
        // route, or the call goes quiet while the screen still says "Your turn".
        configChanges = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.onMic != nil else { return }
                self.engine.inputNode.removeTap(onBus: 0)
                try? self.run()
            }
        }
    }

    /// Connects the player, puts the tap on the mic and starts the engine.
    ///
    /// The tap takes whatever format the input hands it (`format: nil`): a format read ahead of
    /// time can differ from the one the tap gets once voice processing is on, or with a Bluetooth
    /// headset or several mic channels, and AVAudioEngine throws on the mismatch, which ended the
    /// app. Each buffer's first channel goes to a converter made for its rate, then out as 16 kHz PCM16.
    private func run() throws {
        guard let onMic else { return }
        let input = engine.inputNode
        let hardware = input.inputFormat(forBus: 0)
        guard hardware.sampleRate > 0, hardware.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
        engine.connect(player, to: engine.mainMixerNode, format: playback)

        let mic = MicConverter(wire: wire)
        input.installTap(onBus: 0, bufferSize: 1600, format: nil) { buffer, _ in
            guard let data = mic.convert(buffer) else { return }
            data.withUnsafeBytes { raw in
                onMic(data, Self.loudness(raw.bindMemory(to: Int16.self)))
            }
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        player.play()
    }

    /// Schedules one chunk of agent speech. Returns where it starts on the player's clock (after
    /// what is queued, or now if the player ran dry) and its loudness in `LipSync.window` steps,
    /// rising fast and falling slowly so the envelope reads like the voice, not the waveform.
    func play(_ pcm: Data) -> (startsAt: TimeInterval, levels: [Double]) {
        let frames = pcm.count / 2
        let startsAt: TimeInterval
        if let playhead {
            startsAt = max(queuedUntil, playhead)
        } else {
            let start = wallStart ?? .now
            wallStart = start
            startsAt = max(queuedUntil, Date.now.timeIntervalSince(start))
        }
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: playback, frameCapacity: AVAudioFrameCount(frames)),
              let out = buffer.floatChannelData?[0] else { return (startsAt, []) }
        buffer.frameLength = AVAudioFrameCount(frames)
        let step = Int(Self.sampleRate * LipSync.window)
        var levels: [Double] = []
        pcm.withUnsafeBytes { raw in
            let samples = raw.bindMemory(to: Int16.self)
            for i in 0..<frames { out[i] = Float(samples[i]) / Float(Int16.max) }
            for start in stride(from: 0, to: frames, by: step) {
                let window = UnsafeBufferPointer(rebasing: samples[start..<min(frames, start + step)])
                let target = Self.loudness(window, gain: Self.agentGain)
                lastLevel += (target - lastLevel) * (target > lastLevel ? 0.7 : 0.3)
                levels.append(lastLevel)
            }
        }
        let generation = self.generation
        // Played back, not consumed: the player takes a buffer well before it leaves the speaker.
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            self?.onPlayed?(generation)
        }
        queuedUntil = startsAt + Double(frames) / Self.sampleRate
        return (startsAt, levels)
    }

    /// The learner talked over Bang: drop what is queued. Stopping the player resets its clock.
    func interrupt() {
        generation += 1
        player.stop()
        player.play()
        queuedUntil = 0
        lastLevel = 0
        wallStart = nil
    }

    func stop() {
        if let configChanges { NotificationCenter.default.removeObserver(configChanges) }
        configChanges = nil
        onMic = nil
        engine.inputNode.removeTap(onBus: 0)
        player.stop()
        engine.stop()
        onPlayed = nil
        queuedUntil = 0
        lastLevel = 0
        wallStart = nil
        generation += 1
        // Back to the feed's playback setup, or clips would play through the call's voice-chat
        // route, quieter and ducked, after a talk.
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.playback, mode: .moviePlayback)
    }

    /// The agent's voice arrives about three times quieter than the mic hears the learner (an RMS
    /// near 0.04 on its syllables, measured on a live call), so it gets its own gain to reach the
    /// same 0.5 to 0.9.
    private static let agentGain = 18.0

    /// RMS times `gain`, so normal speech lands around 0.5 to 0.9.
    private static func loudness(_ samples: UnsafeBufferPointer<Int16>, gain: Double = 6) -> Double {
        guard !samples.isEmpty else { return 0 }
        var sum = 0.0
        for s in samples {
            let v = Double(s) / Double(Int16.max)
            sum += v * v
        }
        let rms = (sum / Double(samples.count)).squareRoot()
        return min(1, rms * gain)
    }
}

/// Turns mic buffers into the agent's 16 kHz mono PCM16. Lives on the audio thread: the tap calls
/// it one buffer at a time, and it rebuilds its converter only if the mic's rate changes (a
/// headset plugged in mid-call).
nonisolated private final class MicConverter: @unchecked Sendable {
    private let wire: AVAudioFormat
    private var mono: AVAudioFormat?
    private var converter: AVAudioConverter?

    init(wire: AVAudioFormat) {
        self.wire = wire
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> Data? {
        let frames = Int(buffer.frameLength)
        guard frames > 0, let channels = buffer.floatChannelData else { return nil }
        let rate = buffer.format.sampleRate
        if mono?.sampleRate != rate {
            mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
            converter = mono.flatMap { AVAudioConverter(from: $0, to: wire) }
        }
        guard let mono, let converter,
              let first = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: AVAudioFrameCount(frames)),
              let target = first.floatChannelData?[0] else { return nil }
        first.frameLength = AVAudioFrameCount(frames)
        // The first channel only. Interleaved buffers keep every channel in one run.
        let stride = buffer.format.isInterleaved ? Int(buffer.format.channelCount) : 1
        for i in 0..<frames { target[i] = channels[0][i * stride] }

        let capacity = AVAudioFrameCount(Double(frames) * wire.sampleRate / rate) + 32
        guard let out = AVAudioPCMBuffer(pcmFormat: wire, frameCapacity: capacity) else { return nil }
        var fed = false
        converter.convert(to: out, error: nil) { _, status in
            if fed {
                status.pointee = .noDataNow
                return nil
            }
            fed = true
            status.pointee = .haveData
            return first
        }
        guard out.frameLength > 0, let samples = out.int16ChannelData?[0] else { return nil }
        return Data(bytes: samples, count: Int(out.frameLength) * 2)
    }
}
