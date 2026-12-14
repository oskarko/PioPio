import Foundation

/// The symbol shown in the menu bar. Each has an outline form when idle and a filled one while a
/// session runs. `countdownOnly` shows only the remaining time (or ∞) during a session.
public enum MenuBarIcon: String, CaseIterable, Sendable, Identifiable {
    case bird, birdCircle, egg, dot, countdownOnly

    public var id: String { rawValue }

    public func symbolName(active: Bool) -> String {
        switch self {
        case .bird, .countdownOnly: active ? "bird.fill" : "bird"
        case .birdCircle: active ? "bird.circle.fill" : "bird.circle"
        case .egg: active ? "oval.portrait.fill" : "oval.portrait"
        case .dot: active ? "circle.fill" : "circle"
        }
    }

    /// Whether the symbol is drawn: the countdown-only style hides it during a session.
    public func showsSymbol(active: Bool) -> Bool {
        !(self == .countdownOnly && active)
    }
}
