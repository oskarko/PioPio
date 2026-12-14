import AppKit
import CoreLocation
import EventKit
import PioPioCore
import SwiftUI
import UniformTypeIdentifiers

/// Rules that start a session while they match and stop it when none does.
struct AutomationSettingsView: View {
    @Bindable var settings: Preferences
    let monitor: AutomationMonitor
    @State private var newProcess = ""
    @State private var newNetwork = ""

    var body: some View {
        Form {
            Section {
                if monitor.reasons.isEmpty {
                    Text(settings.anyRuleEnabled ? "No rule matches right now." : "No rule is on.")
                        .foregroundStyle(.secondary)
                } else {
                    Label {
                        Text("Matching now: \(monitor.reasons.formatted(.list(type: .and)))")
                    } icon: {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
            } footer: {
                Text("While any rule below matches, PíoPío keeps the Mac awake, and lets it sleep again when none does. Sessions you start yourself always win: rules never stop them. If you stop an automatic session, rules wait until they stop matching.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            appsSection
            processSection
            activitySection
            calendarSection
            scheduleSection

            Section("Places") {
                Toggle("While an external display is connected", isOn: $settings.displayRuleEnabled)
                wifiRows
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Apps

    private var appsSection: some View {
        Section("Apps") {
            Toggle("While any of these apps is running", isOn: $settings.appsRuleEnabled)
            ForEach(settings.watchedApps) { app in
                HStack {
                    Image(nsImage: Self.icon(for: app.bundleID))
                        .resizable()
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                    Text(app.name)
                    Spacer()
                    removeButton(String(localized: "Remove \(app.name)")) {
                        settings.watchedApps.removeAll { $0.id == app.id }
                    }
                }
            }
            Button("Add App…", action: chooseApps)
        }
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = String(localized: "Add")
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier,
                  !settings.watchedApps.contains(where: { $0.bundleID == id }) else { continue }
            let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            settings.watchedApps.append(WatchedApp(bundleID: id, name: name))
        }
        if !settings.watchedApps.isEmpty { settings.appsRuleEnabled = true }
    }

    private static func icon(for bundleID: String) -> NSImage {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return NSWorkspace.shared.icon(for: .application)
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    // MARK: Processes

    private var processSection: some View {
        Section {
            Toggle("While any of these processes is running", isOn: $settings.processRuleEnabled)
            ForEach(settings.watchedProcesses, id: \.self) { entry in
                HStack {
                    Text(verbatim: entry).font(.body.monospaced())
                    Spacer()
                    removeButton(String(localized: "Remove \(entry)")) {
                        settings.watchedProcesses.removeAll { $0 == entry }
                    }
                }
            }
            HStack {
                TextField("Process name or PID", text: $newProcess)
                    .onSubmit(addProcess)
                Button("Add", action: addProcess)
                    .disabled(newProcess.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            Text("Processes")
        } footer: {
            Text("For example xcodebuild, ffmpeg, rsync or curl. A number is taken as a process ID.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func addProcess() {
        let entry = newProcess.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entry.isEmpty else { return }
        if !settings.watchedProcesses.contains(entry) { settings.watchedProcesses.append(entry) }
        settings.processRuleEnabled = true
        newProcess = ""
    }

    // MARK: Activity

    private var activitySection: some View {
        Section {
            Toggle("While the CPU is busy", isOn: $settings.cpuRuleEnabled)
            if settings.cpuRuleEnabled {
                Stepper(value: $settings.cpuThreshold, in: Preferences.cpuThresholdRange, step: 5) {
                    LabeledContent("Above") {
                        Text((settings.cpuThreshold / 100).formatted(.percent.precision(.fractionLength(0))))
                    }
                }
                if let load = monitor.cpuLoad {
                    Text("Now: \((load / 100).formatted(.percent.precision(.fractionLength(0))))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("While the network is busy", isOn: $settings.networkRuleEnabled)
            if settings.networkRuleEnabled {
                LabeledContent("Above") {
                    HStack(spacing: 6) {
                        TextField("Above", value: $settings.networkThreshold, format: .number.precision(.fractionLength(0)))
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("KB/s")
                    }
                }
                if let rate = monitor.networkRate {
                    Text("Now: \(rate.formatted(.number.precision(.fractionLength(0)))) KB/s")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Activity")
        } footer: {
            Text("Activity must stay above the threshold for a minute to start a session, and below it for a minute to end it, so short spikes are ignored. Network counts data received and sent on every interface.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Calendar

    private var calendarSection: some View {
        Section {
            Toggle("During events in these calendars", isOn: $settings.calendarRuleEnabled)
            if settings.calendarRuleEnabled {
                switch monitor.calendarStatus {
                case .fullAccess:
                    let calendars = monitor.calendars()
                    if calendars.isEmpty {
                        Text("No calendars found.").foregroundStyle(.secondary)
                    }
                    ForEach(calendars, id: \.calendarIdentifier) { calendar in
                        Toggle(isOn: calendarBinding(calendar.calendarIdentifier)) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(nsColor: calendar.color ?? .systemGray))
                                    .frame(width: 9, height: 9)
                                    .accessibilityHidden(true)
                                Text(verbatim: calendar.title)
                                Text(verbatim: calendar.source.title)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                case .notDetermined:
                    Button("Allow Calendar Access…") {
                        Task { await monitor.requestCalendarAccess() }
                    }
                default:
                    Text("PíoPío cannot read your calendars. Allow it in System Settings → Privacy & Security → Calendars.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button("Open Privacy Settings") {
                        Self.openPrivacy("Privacy_Calendars")
                    }
                }
            }
        } header: {
            Text("Calendar")
        } footer: {
            Text("Read-only, and only on this Mac: PíoPío looks at when events in the calendars you tick start and end. All-day events and events shown as free are ignored.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func calendarBinding(_ id: String) -> Binding<Bool> {
        Binding(
            get: { settings.watchedCalendars.contains(id) },
            set: { on in
                settings.watchedCalendars.removeAll { $0 == id }
                if on { settings.watchedCalendars.append(id) }
            })
    }

    // MARK: Schedule

    private var scheduleSection: some View {
        Section("Schedule") {
            Toggle("On a weekly schedule", isOn: $settings.scheduleRuleEnabled)
            if settings.scheduleRuleEnabled {
                ForEach($settings.scheduleRules) { $rule in
                    ScheduleRuleRow(rule: $rule) {
                        settings.scheduleRules.removeAll { $0.id == rule.id }
                    }
                }
                Button("Add Time Range") {
                    settings.scheduleRules.append(ScheduleRule())
                }
            }
        }
    }

    // MARK: Wi-Fi

    @ViewBuilder
    private var wifiRows: some View {
        Toggle("While connected to these Wi-Fi networks", isOn: $settings.wifiRuleEnabled)
        if settings.wifiRuleEnabled {
            ForEach(settings.wifiNetworks, id: \.self) { network in
                HStack {
                    Image(systemName: "wifi").accessibilityHidden(true)
                    Text(verbatim: network)
                    Spacer()
                    removeButton(String(localized: "Remove \(network)")) {
                        settings.wifiNetworks.removeAll { $0 == network }
                    }
                }
            }
            HStack {
                TextField("Network name", text: $newNetwork)
                    .onSubmit { addNetwork(newNetwork) }
                Button("Add") { addNetwork(newNetwork) }
                    .disabled(newNetwork.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            switch monitor.locationStatus {
            case .notDetermined:
                Text("macOS only tells apps the name of the Wi-Fi network if they may use Location. PíoPío never reads or stores where you are.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Allow Location Access…") { monitor.requestLocationAccess() }
            case .denied, .restricted:
                Text("Without Location access, macOS hides the network name, so this rule cannot match.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Button("Open Privacy Settings") { Self.openPrivacy("Privacy_LocationServices") }
            default:
                if let current = monitor.currentNetwork, !settings.wifiNetworks.contains(current) {
                    Button("Add Current Network (\(current))") { addNetwork(current) }
                }
            }
        }
    }

    private func addNetwork(_ name: String) {
        let network = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !network.isEmpty else { return }
        if !settings.wifiNetworks.contains(network) { settings.wifiNetworks.append(network) }
        newNetwork = ""
    }

    // MARK: Helpers

    private func removeButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "minus.circle.fill")
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .help(label)
        .accessibilityLabel(label)
    }

    private static func openPrivacy(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Weekdays and a start and end time for one range of the weekly schedule.
private struct ScheduleRuleRow: View {
    @Binding var rule: ScheduleRule
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Self.orderedWeekdays, id: \.self) { weekday in
                    Toggle(isOn: weekdayBinding(weekday)) {
                        Text(verbatim: Self.symbol(weekday))
                            .frame(minWidth: 22)
                    }
                    .toggleStyle(.button)
                    .accessibilityLabel(Text(verbatim: Calendar.current.weekdaySymbols[weekday - 1]))
                }
                Spacer()
                Button(action: remove) {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help(String(localized: "Remove this time range"))
                .accessibilityLabel(String(localized: "Remove this time range"))
            }
            HStack {
                DatePicker("From", selection: minutesBinding(\.start), displayedComponents: .hourAndMinute)
                DatePicker("to", selection: minutesBinding(\.end), displayedComponents: .hourAndMinute)
            }
            if rule.end <= rule.start {
                Text(rule.end == rule.start ? "All day." : "Ends the next day.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    /// Weekdays in the order of the user's calendar, so Monday comes first where it does.
    private static var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private static func symbol(_ weekday: Int) -> String {
        Calendar.current.shortWeekdaySymbols[weekday - 1]
    }

    private func weekdayBinding(_ weekday: Int) -> Binding<Bool> {
        Binding(
            get: { rule.weekdays.contains(weekday) },
            set: { on in
                if on { rule.weekdays.insert(weekday) } else { rule.weekdays.remove(weekday) }
            })
    }

    private func minutesBinding(_ keyPath: WritableKeyPath<ScheduleRule, Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: rule[keyPath: keyPath] / 60, minute: rule[keyPath: keyPath] % 60,
                                      second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                rule[keyPath: keyPath] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            })
    }
}
