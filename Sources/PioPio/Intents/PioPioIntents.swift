import AppIntents
import Foundation

/// Shortcuts, Spotlight and Siri actions. They run inside the app, which macOS opens if needed.

enum PioPioIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady

    var localizedStringResource: LocalizedStringResource {
        "PíoPío is still starting. Try again in a moment."
    }
}

@MainActor
private func runningApp() throws -> AppDelegate {
    guard let app = AppDelegate.shared else { throw PioPioIntentError.notReady }
    return app
}

struct StartKeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake"
    static let description = IntentDescription("Starts a session with no time limit, or for a number of minutes.")

    @Parameter(title: "Minutes", description: "Leave empty for no time limit.", inclusiveRange: (1, 1435))
    var minutes: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Keep the Mac awake for \(\.$minutes) minutes")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let app = try runningApp()
        app.startSession(minutes: minutes)
        return .result(dialog: IntentDialog(stringLiteral: app.statusText()))
    }
}

struct StopKeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Keeping Mac Awake"
    static let description = IntentDescription("Stops the running session and the cursor helper.")

    @MainActor
    func perform() async throws -> some IntentResult {
        try runningApp().stopSession()
        return .result()
    }
}

struct ToggleKeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Keep Awake"
    static let description = IntentDescription("Starts a session with no time limit, or stops the running one.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        let app = try runningApp()
        app.toggleSession()
        return .result(value: app.isKeepingAwake)
    }
}

struct GetKeepAwakeStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Is Mac Kept Awake"
    static let description = IntentDescription("Tells whether PíoPío is keeping the Mac awake right now.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let app = try runningApp()
        return .result(value: app.isKeepingAwake, dialog: IntentDialog(stringLiteral: app.statusText()))
    }
}

struct PioPioShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartKeepAwakeIntent(),
                    phrases: ["Keep my Mac awake with \(.applicationName)", "Start \(.applicationName)"],
                    shortTitle: "Keep Awake", systemImageName: "bird.fill")
        AppShortcut(intent: StopKeepAwakeIntent(),
                    phrases: ["Stop \(.applicationName)", "Let my Mac sleep with \(.applicationName)"],
                    shortTitle: "Stop", systemImageName: "bird")
        AppShortcut(intent: GetKeepAwakeStatusIntent(),
                    phrases: ["Is \(.applicationName) on"],
                    shortTitle: "Status", systemImageName: "info.circle")
    }
}

/// A Focus filter: while the Focus is on, pause the cursor helper or the whole session. When the
/// Focus ends, macOS runs the filter again with the default values, which resume everything.
struct PioPioFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Pause PíoPío"
    static let description: IntentDescription? = IntentDescription("Pauses the cursor helper, or the whole session, while this Focus is on.")

    @Parameter(title: "Pause cursor activity", default: false)
    var pauseCursor: Bool

    @Parameter(title: "Let the Mac sleep", default: false)
    var pauseSession: Bool

    var displayRepresentation: DisplayRepresentation {
        switch (pauseCursor, pauseSession) {
        case (_, true): DisplayRepresentation(title: "Let the Mac sleep")
        case (true, false): DisplayRepresentation(title: "Pause cursor activity")
        case (false, false): DisplayRepresentation(title: "No change")
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        try runningApp().applyFocusFilter(pauseCursor: pauseCursor, pauseSession: pauseSession)
        return .result()
    }
}
