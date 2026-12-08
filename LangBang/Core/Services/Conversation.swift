import AVFoundation
import Foundation
import Observation

/// A spoken conversation with Bang, the ElevenLabs agent that practises the learner's saved words.
///
/// The agent is public, so the app only needs its ID: no key ever ships in the bundle. Audio runs both
/// ways as 16 kHz mono PCM16 over one WebSocket. The mic streams while the session is live, the agent's
/// reply plays through a player node, and `level` (0...1) follows whichever side is talking so the orb
/// can breathe with it.
@Observable
final class Conversation {
    enum Phase: Equatable {
        case idle, connecting, listening, speaking
        case failed(String)
    }

    static let agentID = "agent_7601m9bgd43kfrbb7g9xg21am35q"

    private(set) var phase: Phase = .idle
    /// The agent's latest line, Japanese first with an English gloss under it.
    private(set) var agentLine = ""
    /// What the learner just said, as the agent heard it.
    private(set) var userLine = ""
    /// Loudness of whoever is talking, smoothed for the orb.
    private(set) var level: Double = 0

    var isLive: Bool {
        switch phase {
        case .connecting, .listening, .speaking: true
        default: false
        }
    }

    private var socket: URLSessionWebSocketTask?
    private let audio = ConversationAudio()
    private var pendingChunks = 0

    /// Opens the session. The three variables fill the agent prompt's placeholders.
    func start(level: String, savedWords: String, firstLine: String) async {
        guard !isLive else { return }
        agentLine = ""
        userLine = ""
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
                onPlayed: {
                    Task { @MainActor in owner.value?.chunkPlayed() }
                })
        } catch {
            stop()
            phase = .failed("The microphone would not start.")
            return
        }
        receive()
    }

    func stop() {
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        audio.stop()
        pendingChunks = 0
        level = 0
        phase = .idle
    }

    // MARK: Events

    private func micChunk(_ chunk: Data, loudness: Double) {
        guard socket != nil else { return }
        send(["user_audio_chunk": chunk.base64EncodedString()])
        if phase == .listening { level = smoothed(loudness) }
    }

    private func chunkPlayed() {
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
                    if self.isLive {
                        self.stop()
                        self.phase = .failed("The line dropped. Try again.")
                    }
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
            level = smoothed(audio.play(pcm))
        case "agent_response":
            if let event = message["agent_response_event"] as? [String: Any],
               let line = event["agent_response"] as? String {
                agentLine = line
            }
        case "user_transcript":
            if let event = message["user_transcription_event"] as? [String: Any],
               let line = event["user_transcript"] as? String {
                userLine = line
            }
        case "interruption":
            audio.interrupt()
            pendingChunks = 0
            phase = .listening
        case "ping":
            if let event = message["ping_event"] as? [String: Any], let id = event["event_id"] {
                send(["type": "pong", "event_id": id])
            }
        default:
            break
        }
    }

    private func send(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        socket?.send(.string(text)) { _ in }
    }

    /// Rises fast and falls slowly, so the orb swells on a syllable and settles between words.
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
    private let wire = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
    private let playback = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
    private var onPlayed: (@Sendable () -> Void)?

    func start(onMic: @escaping @Sendable (Data, Double) -> Void, onPlayed: @escaping @Sendable () -> Void) throws {
        self.onPlayed = onPlayed
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)

        let input = engine.inputNode
        // Echo cancellation keeps Bang from hearing itself through the speaker. The simulator can refuse it.
        try? input.setVoiceProcessingEnabled(true)

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: playback)

        let micFormat = input.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: micFormat, to: wire) else {
            throw CocoaError(.featureUnsupported)
        }
        let wire = self.wire
        input.installTap(onBus: 0, bufferSize: 1600, format: micFormat) { buffer, _ in
            let ratio = wire.sampleRate / micFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: wire, frameCapacity: capacity) else { return }
            var fed = false
            converter.convert(to: out, error: nil) { _, status in
                if fed {
                    status.pointee = .noDataNow
                    return nil
                }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            guard out.frameLength > 0, let samples = out.int16ChannelData?[0] else { return }
            let count = Int(out.frameLength)
            let data = Data(bytes: samples, count: count * 2)
            onMic(data, Self.loudness(UnsafeBufferPointer(start: samples, count: count)))
        }

        engine.prepare()
        try engine.start()
        player.play()
    }

    /// Schedules one chunk of agent speech and returns how loud it is.
    func play(_ pcm: Data) -> Double {
        let frames = pcm.count / 2
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: playback, frameCapacity: AVAudioFrameCount(frames)),
              let out = buffer.floatChannelData?[0] else { return 0 }
        buffer.frameLength = AVAudioFrameCount(frames)
        let loudness = pcm.withUnsafeBytes { raw -> Double in
            let samples = raw.bindMemory(to: Int16.self)
            for i in 0..<frames { out[i] = Float(samples[i]) / Float(Int16.max) }
            return Self.loudness(samples)
        }
        player.scheduleBuffer(buffer) { [weak self] in self?.onPlayed?() }
        return loudness
    }

    /// The learner talked over Bang: drop what is queued.
    func interrupt() {
        player.stop()
        player.play()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        player.stop()
        engine.stop()
        onPlayed = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// RMS mapped so normal speech lands around 0.5 to 0.9.
    private static func loudness(_ samples: UnsafeBufferPointer<Int16>) -> Double {
        guard !samples.isEmpty else { return 0 }
        var sum = 0.0
        for s in samples {
            let v = Double(s) / Double(Int16.max)
            sum += v * v
        }
        let rms = (sum / Double(samples.count)).squareRoot()
        return min(1, rms * 6)
    }
}
