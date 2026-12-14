import Carbon.HIToolbox

/// The emergency stop shortcuts the user can choose from.
public enum HotKeyPreset: String, CaseIterable, Identifiable, Sendable {
    case controlOptionCommandS
    case controlOptionCommandP
    case controlOptionCommandPeriod
    case controlOptionCommandEscape
    case off

    public static let `default` = HotKeyPreset.controlOptionCommandS

    public var id: String { rawValue }

    /// Carbon virtual key code, or nil for `.off`.
    public var keyCode: Int? {
        switch self {
        case .controlOptionCommandS: kVK_ANSI_S
        case .controlOptionCommandP: kVK_ANSI_P
        case .controlOptionCommandPeriod: kVK_ANSI_Period
        case .controlOptionCommandEscape: kVK_Escape
        case .off: nil
        }
    }

    /// Carbon modifier mask.
    public var carbonModifiers: Int { controlKey | optionKey | cmdKey }

    /// Key equivalent for an NSMenuItem (shown with ⌃⌥⌘ in the menu).
    public var keyEquivalent: String {
        switch self {
        case .controlOptionCommandS: "s"
        case .controlOptionCommandP: "p"
        case .controlOptionCommandPeriod: "."
        case .controlOptionCommandEscape: "\u{1b}"
        case .off: ""
        }
    }

    /// Human-readable symbol, such as ⌃⌥⌘S. Empty for `.off`.
    public var symbol: String {
        switch self {
        case .controlOptionCommandS: "⌃⌥⌘S"
        case .controlOptionCommandP: "⌃⌥⌘P"
        case .controlOptionCommandPeriod: "⌃⌥⌘."
        case .controlOptionCommandEscape: "⌃⌥⌘⎋"
        case .off: ""
        }
    }
}
