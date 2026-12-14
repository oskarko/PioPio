import Foundation

/// A time range on chosen weekdays, for example 9:00 to 17:30 from Monday to Friday.
public struct ScheduleRule: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    /// Calendar weekdays: 1 is Sunday, 7 is Saturday.
    public var weekdays: Set<Int>
    /// Minutes after midnight, 0..<1440.
    public var start: Int
    /// Minutes after midnight. An end at or before the start runs past midnight into the next day.
    public var end: Int

    public static let workdays: Set<Int> = [2, 3, 4, 5, 6]

    public init(id: UUID = UUID(), weekdays: Set<Int> = ScheduleRule.workdays, start: Int = 9 * 60, end: Int = 17 * 60 + 30) {
        self.id = id
        self.weekdays = weekdays.filter { (1...7).contains($0) }
        self.start = start.clamped(to: 0...1439)
        self.end = end.clamped(to: 0...1439)
    }

    /// Whether the range covers `date`. A range that starts on a chosen day keeps going after
    /// midnight even if the next day is not chosen.
    public func contains(_ date: Date, calendar: Calendar) -> Bool {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = parts.weekday else { return false }
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if end > start {
            return weekdays.contains(weekday) && minute >= start && minute < end
        }
        let previous = weekday == 1 ? 7 : weekday - 1
        return (weekdays.contains(weekday) && minute >= start)
            || (weekdays.contains(previous) && minute < end)
    }
}

public extension Array where Element == ScheduleRule {
    func contains(_ date: Date, calendar: Calendar) -> Bool {
        contains { $0.contains(date, calendar: calendar) }
    }
}
