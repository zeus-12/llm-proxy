import Foundation

enum VoiceUpstreamError: LocalizedError, Equatable {
    case refused(String)
    case rejected(status: Int)
    case disconnected
    case stalled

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
        }
    }
}

/// How a session with Claude ended, from what the closed socket reports.
struct VoiceUpstreamEnd {
    var closeStreamSent: Bool
    var closeCode: URLSessionWebSocketTask.CloseCode
    var httpStatus: Int?
    var heardSpeech: Bool

    /// nil when the transcript is complete.
    var error: VoiceUpstreamError? {
        if let httpStatus, httpStatus != 101 { return .rejected(status: httpStatus) }
        guard closeStreamSent else { return .disconnected }
        switch closeCode {
        case .normalClosure:
            return nil
        // Claude closes with 1001 instead of 1000 when it heard no speech.
        case .goingAway where !heardSpeech:
            return nil
        default:
            return .disconnected
        }
    }
}
