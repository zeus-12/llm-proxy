import Foundation

enum VoiceUpstreamError: LocalizedError, Equatable {
    case refused(String)
    case rejected(status: Int)
    case disconnected
    case stalled
    case unprocessed
    case noCredentials(String)

    var errorDescription: String? {
        switch self {
        case .refused(let reason):
            return "Claude refused the transcription: \(reason)"
        case .rejected(let status):
            return "Claude rejected the connection with HTTP \(status)."
        case .disconnected:
            return "The connection to Claude was lost before the transcript was complete."
        case .stalled:
            return "Claude stopped responding before the transcript was complete."
        case .unprocessed:
            return "Claude closed the stream without reading the audio."
        case .noCredentials(let reason):
            return reason
        }
    }
}

/// How a session with Claude ended, from Claude's last message and the closed socket.
struct VoiceUpstreamEnd {
    var closeStreamSent: Bool
    var closeCode: URLSessionWebSocketTask.CloseCode
    var httpStatus: Int?
    var sentAudio: Bool
    var heardSpeech: Bool
    /// What Claude's `TranscriptStreamEnd` says. A stream closed too soon after it opened gets none, and its audio is not read.
    var saysComplete: Bool?

    /// nil when the transcript is complete.
    var error: VoiceUpstreamError? {
        if let httpStatus, httpStatus != 101 { return .rejected(status: httpStatus) }
        guard closeStreamSent else { return .disconnected }
        if let saysComplete { return saysComplete ? nil : .disconnected }
        if !heardSpeech, [.normalClosure, .goingAway].contains(closeCode) { return sentAudio ? .unprocessed : nil }
        return closeCode == .normalClosure ? nil : .disconnected
    }
}
