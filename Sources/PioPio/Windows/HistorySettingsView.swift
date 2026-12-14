import Charts
import PioPioCore
import SwiftUI

/// Time kept awake per day, stored only on this Mac.
struct HistorySettingsView: View {
    @Bindable var settings: Preferences
    let clear: () -> Void
    @State private var confirmClear = false

    private static let shownDays = 14

    var body: some View {
        let days = settings.usageHistory.days(Self.shownDays, endingAt: Date(), calendar: .current)
        let week = days.suffix(7).reduce(0) { $0 + $1.seconds }
        Form {
            Section {
                Chart(days, id: \.day) { entry in
                    BarMark(x: .value("Day", entry.day, unit: .day),
                            y: .value("Hours", Double(entry.seconds) / 3600))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel(Text(entry.day.formatted(.dateTime.weekday(.wide).day().month())))
                        .accessibilityValue(Text(verbatim: DurationText.short(TimeInterval(entry.seconds))))
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 2)) {
                        AxisValueLabel(format: .dateTime.day().month(.defaultDigits))
                        AxisGridLine()
                    }
                }
                .chartYAxisLabel("Hours")
                .frame(height: 200)
                .padding(.vertical, 4)
                LabeledContent("Today") {
                    Text(verbatim: DurationText.short(TimeInterval(days.last?.seconds ?? 0)))
                }
                LabeledContent("Last 7 days") {
                    Text(verbatim: DurationText.short(TimeInterval(week)))
                }
            } header: {
                Text("Kept awake, last \(Self.shownDays) days")
            }

            Section {
                Toggle("Record history", isOn: $settings.recordHistory)
                Button("Clear History…", role: .destructive) { confirmClear = true }
                    .disabled(settings.usageHistory.isEmpty)
            } footer: {
                Text("Stored only on this Mac and never sent anywhere. Days older than \(UsageHistory.keptDays) are deleted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Clear the whole history?", isPresented: $confirmClear) {
            Button("Clear History", role: .destructive, action: clear)
        }
    }
}
