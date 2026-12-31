import Foundation
import os

/// One transcription with Claude, sent again on a new stream when Claude closes one without reading its audio.
final class ClaudeVoiceBridge {
    /// How long each further stream stays open. Claude reads nothing from one that ends too soon after opening,
    /// and never says when it is ready; most were within 2 seconds and nearly all within 3.
    private static let retryLives: [Duration] = [.seconds(3), .seconds(4)]
    /// A minute of 16 kHz mono Int16. A longer recording that Claude didn't read is reported, not sent again.
    private static let resendLimit = 60 * 32_000

    /// The transcript so far, as it grows (background thread).
    var onInterim: ((String) -> Void)?
    /// Each segment's text as it grows and settles (background thread), alongside `onInterim`.
    var onEvent: ((TranscriptEvent) -> Void)?
    /// Called once with everything heard, and why it is incomplete if it is
    /// (background thread). An error can come before `finish()`.
    var onEnd: ((_ transcript: String, _ error: VoiceUpstreamError?) -> Void)?

    private struct State {
        var stream: ClaudeVoiceStream
        /// Everything sent. nil once Claude shows that it is reading, or past `resendLimit`.
        var unread: Data? = Data()
        var retries = 0
        var isFinished = false
        var isCancelled = false
    }
    private let state: OSAllocatedUnfairLock<State>
    private let tag: String

    /// Throws if the Keychain token can't be read.
    init(tag: String = "----") throws {
        self.tag = tag
        state = OSAllocatedUnfairLock(uncheckedState: State(stream: try ClaudeVoiceStream(tag: tag)))
    }

    /// Must be called once, after the callbacks are set.
    func start() {
        run(state.withLockUnchecked { $0.stream })
    }

    /// Feed a chunk of 16 kHz mono linear16 PCM.
    func sendAudio(_ pcm: Data) {
        state.withLockUnchecked { state -> ClaudeVoiceStream? in
            guard !state.isFinished else { return nil }
            state.unread?.append(pcm)
            if let unread = state.unread, unread.count > Self.resendLimit { state.unread = nil }
            return state.stream
        }?.sendAudio(pcm)
    }

    func keepAlive() {
        state.withLockUnchecked { $0.stream }.keepAlive()
    }

    /// Ends the audio. What is still queued is sent, then `onEnd` reports the result.
    func finish() {
        state.withLockUnchecked { state -> ClaudeVoiceStream? in
            guard !state.isFinished else { return nil }
            state.isFinished = true
            return state.stream
        }?.finish()
    }

    func cancel() {
        state.withLockUnchecked {
            $0.isCancelled = true
            return $0.stream
        }.cancel()
    }

    private func run(_ stream: ClaudeVoiceStream) {
        stream.onEvent = { [weak self] event in
            self?.state.withLockUnchecked { $0.unread = nil }
            self?.onEvent?(event)
        }
        stream.onInterim = { [weak self] in self?.onInterim?($0) }
        stream.onEnd = { [weak self] in self?.ended($0, $1) }
        stream.start()
    }

    private func ended(_ transcript: String, _ error: VoiceUpstreamError?) {
        guard error == .unprocessed, let (audio, minimumLife) = resend() else {
            onEnd?(transcript, error)
            return
        }
        VoiceLog.write(tag, "sending the audio again on a new stream")
        let stream: ClaudeVoiceStream
        do {
            stream = try ClaudeVoiceStream(tag: tag, minimumLife: minimumLife)
        } catch {
            onEnd?(transcript, .noCredentials(error.localizedDescription))
            return
        }
        let isCancelled = state.withLockUnchecked {
            $0.stream = stream
            return $0.isCancelled
        }
        guard !isCancelled else { return }
        run(stream)
        stream.sendAudio(audio)
        stream.finish()
    }

    private func resend() -> (audio: Data, minimumLife: Duration)? {
        state.withLockUnchecked {
            guard let unread = $0.unread, $0.retries < Self.retryLives.count else { return nil }
            defer { $0.retries += 1 }
            return (unread, Self.retryLives[$0.retries])
        }
    }
}
