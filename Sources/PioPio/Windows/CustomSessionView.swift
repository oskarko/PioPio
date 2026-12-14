import PioPioCore
import SwiftUI

/// Picks a session length that is not in the menu.
struct CustomSessionView: View {
    let start: (TimeInterval) -> Void
    let cancel: () -> Void
    @State private var hours: Int
    @State private var minutes: Int

    init(initial: TimeInterval, start: @escaping (TimeInterval) -> Void, cancel: @escaping () -> Void) {
        let total = Int(initial) / 60
        _hours = State(initialValue: min(total / 60, 23))
        _minutes = State(initialValue: total % 60 / 5 * 5)
        self.start = start
        self.cancel = cancel
    }

    private var duration: TimeInterval { TimeInterval(hours * 3600 + minutes * 60) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Form {
                Stepper(value: $hours, in: 0...23) {
                    Text("Hours: \(String(hours))")
                }
                Stepper(value: $minutes, in: 0...55, step: 5) {
                    Text("Minutes: \(String(minutes))")
                }
                if duration > 0 {
                    // Re-evaluated every minute, so the time stays right while the window is open.
                    TimelineView(.everyMinute) { context in
                        LabeledContent("Ends at") {
                            Text(context.date.addingTimeInterval(duration), style: .time)
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Keep awake") { start(duration) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(duration == 0)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 340)
        .fixedSize(horizontal: false, vertical: true)
    }
}
