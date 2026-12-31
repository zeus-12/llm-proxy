import Foundation
import os

/// One live transcription session against Claude's speech-to-text WebSocket
/// (Deepgram nova-3 behind the Claude Code subscription OAuth token). Audio is
/// forwarded in capture order through an `AsyncStream`, with `KeepAlive` sent
/// before any audio so Claude never sees frames out of order.
///
/// This is the single owner of the reverse-engineered Claude voice protocol and
/// the Keychain token.
final class ClaudeVoiceStream {
    /// The longest Claude may go without a sign of life once the audio has ended.
    private static let stallLimit: Duration = .seconds(10)
    /// 16 kHz mono Int16.
    private static let bytesPerSecond = 32_000

    private static let session = URLSession(configuration: .default)

    private let ws: URLSessionWebSocketTask
    private let audio: AsyncStream<Data>
    private let audioIn: AsyncStream<Data>.Continuation
    private var sendTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?

    private struct Progress {
        var closeStreamSent = false
        var stalled = false
        var sentAudio = false
        var lastActivity = ContinuousClock.now
        /// When Claude, which hears at about real time, will have heard all that was sent.
        var heardAllBy = ContinuousClock.now
    }
    private let progress = OSAllocatedUnfairLock(initialState: Progress())

    /// Called with the progressive cumulative transcript as it grows
    /// (background thread). Used by the legacy protocol, which has no notion of
    /// segments.
    var onInterim: ((String) -> Void)?

    /// Called with each per-segment event (background thread). Used by the
    /// Deepgram protocol, which must distinguish interim from final results.
    /// Fires alongside `onInterim`, not instead of it.
    var onEvent: ((TranscriptEvent) -> Void)?

    /// Called once with everything heard, and why it is incomplete if it is
    /// (background thread). An error can come before `finish()`.
    var onEnd: ((_ transcript: String, _ error: VoiceUpstreamError?) -> Void)?

    /// Identifies this bridge in the voice trace, so upstream messages can be
    /// matched to the client connection that caused them.
    private let tag: String
    private let minimumLife: Duration

    /// Reads the Keychain token and prepares the Claude WebSocket. Throws if the
    /// token can't be read (surfaced to the client as a protocol error).
    ///
    /// `minimumLife` keeps the stream open at least that long before it ends the audio.
    init(tag: String, minimumLife: Duration = .zero) throws {
        self.tag = tag
        self.minimumLife = minimumLife
        let token = try ClaudeCredentials.accessToken()

        var comps = URLComponents(string: "wss://api.anthropic.com/api/ws/speech_to_text/voice_stream")!
        comps.queryItems = [
            .init(name: "encoding", value: "linear16"),
            .init(name: "sample_rate", value: "16000"),
            .init(name: "channels", value: "1"),
            .init(name: "endpointing_ms", value: "300"),
            .init(name: "utterance_end_ms", value: "1000"),
            .init(name: "language", value: "en"),
            .init(name: "use_conversation_engine", value: "true"),
            .init(name: "stt_provider", value: "deepgram-nova3"),
        ]
        var req = URLRequest(url: comps.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("claude-cli/2.1.187 (external, cli)", forHTTPHeaderField: "User-Agent")
        req.setValue("claude_code_cli", forHTTPHeaderField: "anthropic-client-platform")
        req.setValue("cli", forHTTPHeaderField: "x-app")
        ws = Self.session.webSocketTask(with: req)

        (audio, audioIn) = AsyncStream.makeStream(of: Data.self)
    }

    /// Open the socket and start pumping. Must be called once, after the callbacks are set.
    func start() {
        ws.resume()
        sendTask = Task { [ws, audio, progress, minimumLife] in
            try? await ws.send(.string(#"{"type":"KeepAlive"}"#))
            let opened = ContinuousClock.now
            for await chunk in audio {
                guard (try? await ws.send(.data(chunk))) != nil else { return }
                progress.withLock {
                    $0.sentAudio = true
                    $0.lastActivity = .now
                    $0.heardAllBy = max($0.heardAllBy, .now) + .seconds(Double(chunk.count) / Double(Self.bytesPerSecond))
                }
            }
            try? await Task.sleep(until: opened + minimumLife, clock: .continuous)
            guard !Task.isCancelled else { return }
            progress.withLock { $0.closeStreamSent = true }
            try? await ws.send(.string(#"{"type":"CloseStream"}"#))
        }
        receiveTask = Task { [weak self] in await self?.receiveLoop() }
    }

    /// Feed a chunk of 16 kHz mono linear16 PCM.
    func sendAudio(_ pcm: Data) {
        // A send counts as a sign of life only once it is done, so a long clip goes a second at a time.
        for start in stride(from: pcm.startIndex, to: pcm.endIndex, by: Self.bytesPerSecond) {
            audioIn.yield(pcm[start..<min(start + Self.bytesPerSecond, pcm.endIndex)])
        }
    }

    func keepAlive() {
        Task { [ws] in try? await ws.send(.string(#"{"type":"KeepAlive"}"#)) }
    }

    /// Ends the audio. What is still queued is sent, then `onEnd` reports the result.
    func finish() {
        progress.withLock { $0.lastActivity = .now }
        audioIn.finish()
        Task { [weak self] in await self?.disconnectWhenStalled() }
    }

    func cancel() {
        sendTask?.cancel()
        receiveTask?.cancel()
        audioIn.finish()
        ws.cancel(with: .goingAway, reason: nil)
    }

    private func disconnectWhenStalled() async {
        while ws.state == .running {
            let deadline = progress.withLock { max($0.lastActivity, $0.heardAllBy) } + Self.stallLimit
            guard deadline <= .now else {
                try? await Task.sleep(until: deadline, clock: .continuous)
                continue
            }
            progress.withLock { $0.stalled = true }
            ws.cancel()
            return
        }
    }

    private func receiveLoop() async {
        var accumulator = TranscriptAccumulator()
        var refusal: VoiceUpstreamError?
        var saysComplete: Bool?
        while refusal == nil, saysComplete == nil, let message = await nextMessage() {
            guard case .string(let text) = message else { continue }
            VoiceLog.write(tag, "upstream \(text)")
            guard let data = text.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }
            refusal = Self.refusal(in: obj)
            if obj["type"] as? String == "TranscriptStreamEnd" { saysComplete = obj["complete"] as? Bool }
            if let event = accumulator.handle(obj) {
                onEvent?(event)
                onInterim?(accumulator.interim)
            }
        }
        guard !Task.isCancelled else { return }

        let error = refusal ?? endError(heardSpeech: !accumulator.final.isEmpty, saysComplete: saysComplete)
        VoiceLog.write(tag, "upstream ended: \(error?.localizedDescription ?? "complete")")
        sendTask?.cancel()
        ws.cancel()
        onEnd?(accumulator.final, error)
    }

    private func nextMessage() async -> URLSessionWebSocketTask.Message? {
        do {
            let message = try await ws.receive()
            progress.withLock { $0.lastActivity = .now }
            return message
        } catch {
            VoiceLog.write(tag, "upstream closed (\(ws.closeCode.rawValue)): \(error.localizedDescription)")
            return nil
        }
    }

    static func refusal(in message: [String: Any]) -> VoiceUpstreamError? {
        guard ["TranscriptError", "error"].contains(message["type"] as? String) else { return nil }
        let reason = ["description", "message", "error_code"].lazy.compactMap { message[$0] as? String }.first
        return .refused(reason ?? "no reason given")
    }

    private func endError(heardSpeech: Bool, saysComplete: Bool?) -> VoiceUpstreamError? {
        let progress = progress.withLock { $0 }
        if progress.stalled, saysComplete == nil { return .stalled }
        return VoiceUpstreamEnd(closeStreamSent: progress.closeStreamSent,
                                closeCode: ws.closeCode,
                                httpStatus: (ws.response as? HTTPURLResponse)?.statusCode,
                                sentAudio: progress.sentAudio,
                                heardSpeech: heardSpeech,
                                saysComplete: saysComplete).error
    }
}
