import Foundation

/// How long the Mac was kept awake each day. Stored only in the app's local preferences.
public struct UsageHistory: Codable, Equatable, Sendable {
    /// Seconds per local day, keyed "yyyy-MM-dd".
    public private(set) var secondsByDay: [String: Int] = [:]

    public static let keptDays = 90

    public init() {}

    public var isEmpty: Bool { secondsByDay.isEmpty }

    public mutating func add(seconds: Int, at date: Date, calendar: Calendar) {
        guard seconds > 0 else { return }
        secondsByDay[Self.key(for: date, calendar: calendar), default: 0] += seconds
    }

    /// The last `count` days, oldest first, ending with the day of `date`. Days without use are 0.
    public func days(_ count: Int, endingAt date: Date, calendar: Calendar) -> [(day: Date, seconds: Int)] {
        let today = calendar.startOfDay(for: date)
        return (0..<max(count, 0)).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return (day, secondsByDay[Self.key(for: day, calendar: calendar)] ?? 0)
        }
    }

    /// Drops days older than `keptDays` before `date`.
    public mutating func prune(now date: Date, calendar: Calendar) {
        guard let oldest = calendar.date(byAdding: .day, value: -(Self.keptDays - 1), to: calendar.startOfDay(for: date)) else { return }
        let cutoff = Self.key(for: oldest, calendar: calendar)
        secondsByDay = secondsByDay.filter { $0.key >= cutoff }
    }

    public mutating func clear() {
        secondsByDay = [:]
    }

    static func key(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
