import AppIntents
import SwiftUI
import WidgetKit

@main
struct PioPioControlBundle: WidgetBundle {
    var body: some Widget {
        KeepAwakeControl()
    }
}

/// A Control Center and menu bar button that starts or stops a session. The extension cannot
/// hold the power assertion itself, so it asks the app through its URL scheme.
struct KeepAwakeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oscargarrucho.piopio.toggle") {
            ControlWidgetButton(action: ToggleThroughAppIntent()) {
                Label("Keep Awake", systemImage: "bird.fill")
            }
        }
        .displayName("PíoPío")
        .description("Start or stop keeping the Mac awake.")
    }
}

struct ToggleThroughAppIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Keep Awake"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(URL(string: "piopio://toggle")!))
    }
}
