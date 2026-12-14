import Foundation

/// The session to bring back when the app opens again (opt-in).
public enum SavedSession: Codable, Equatable, Sendable {
    case indefinite
    case until(Date)

    public enum Resume: Equatable, Sendable {
        case indefinite
        case timed(TimeInterval)
    }

    public init(end: Date?) {
        self = end.map(SavedSession.until) ?? .indefinite
    }

    /// What to start now, or nil when a timed session has already run out.
    public func resume(now: Date) -> Resume? {
        switch self {
        case .indefinite:
            return .indefinite
        case .until(let end):
            let remaining = end.timeIntervalSince(now)
            return remaining >= 1 ? .timed(remaining) : nil
        }
    }
}
