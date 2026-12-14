import Foundation

/// Who started the running session.
public enum SessionOrigin: Sendable, Equatable {
    /// From the menu, the hot key, a URL, Shortcuts or a restored session.
    case manual
    /// From an automation rule (apps, processes, activity, calendar, schedule, display, Wi-Fi).
    case automatic
}

/// What the automation wants the app to do after a change.
public enum AutomationAction: Sendable, Equatable {
    case none, start, stop
}

/// Decides when rules start and stop sessions. Manual sessions always win: automation never
/// stops or replaces one. When the user stops a session while a rule still matches, the rules
/// are suppressed until none matches, so the Mac does not wake straight back up.
public struct AutomationController: Sendable, Equatable {
    /// True after the user stopped a session while a rule was matching.
    public private(set) var suppressed = false

    public init() {}

    /// - Parameters:
    ///   - triggered: whether any enabled rule matches right now.
    ///   - session: the origin of the running session, or nil when none runs.
    public mutating func evaluate(triggered: Bool, session: SessionOrigin?) -> AutomationAction {
        guard triggered else {
            suppressed = false
            return session == .automatic ? .stop : .none
        }
        if session != nil || suppressed { return .none }
        return .start
    }

    /// Call when the user (or the battery guard) ends a session, of either origin.
    public mutating func sessionStoppedByUser(triggered: Bool) {
        if triggered { suppressed = true }
    }
}

/// A value that must stay at or above a threshold for a while before it counts, and below it
/// for as long before it stops counting, so short spikes and dips do not start or end sessions.
public struct SustainedThreshold: Sendable, Equatable {
    public var threshold: Double
    public var sustain: TimeInterval
    public private(set) var isActive = false
    private var changingSince: Date?

    public init(threshold: Double, sustain: TimeInterval) {
        self.threshold = threshold
        self.sustain = sustain
    }

    @discardableResult
    public mutating func update(value: Double, now: Date) -> Bool {
        let above = value >= threshold
        if above == isActive {
            changingSince = nil
        } else if let since = changingSince {
            if now.timeIntervalSince(since) >= sustain {
                isActive = above
                changingSince = nil
            }
        } else if sustain <= 0 {
            isActive = above
        } else {
            changingSince = now
        }
        return isActive
    }

    public mutating func reset() {
        isActive = false
        changingSince = nil
    }
}

/// The process entries the user typed: names (matched case-insensitively) or PIDs.
public struct ProcessWatchList: Sendable, Equatable {
    public let names: Set<String>
    public let pids: Set<Int32>

    public init(_ entries: [String]) {
        var names = Set<String>()
        var pids = Set<Int32>()
        for entry in entries {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let pid = Int32(trimmed), pid > 0 {
                pids.insert(pid)
            } else {
                names.insert(trimmed.lowercased())
            }
        }
        self.names = names
        self.pids = pids
    }

    public var isEmpty: Bool { names.isEmpty && pids.isEmpty }

    public func matches(runningNames: Set<String>, isAlive: (Int32) -> Bool) -> Bool {
        if pids.contains(where: isAlive) { return true }
        guard !names.isEmpty else { return false }
        return runningNames.contains { names.contains($0.lowercased()) }
    }
}
