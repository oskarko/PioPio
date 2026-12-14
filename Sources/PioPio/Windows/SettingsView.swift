import AppKit
import PioPioCore
import ServiceManagement
import SwiftUI

/// State owned by the app (not persisted) that the settings window shows.
@MainActor
@Observable
final class RuntimeStatus {
    var hotKeyAvailable = true
    /// Shared so the menu and the settings window never disagree about Open at Login.
    var loginStatus = SMAppService.mainApp.status
}

struct SettingsView: View {
    let settings: Preferences
    let status: RuntimeStatus
    let monitor: AutomationMonitor
    let clearHistory: () -> Void

    var body: some View {
        TabView {
            GeneralSettingsView(settings: settings, status: status)
                .tabItem { Label("General", systemImage: "gearshape") }
            AutomationSettingsView(settings: settings, monitor: monitor)
                .tabItem { Label("Automation", systemImage: "wand.and.stars") }
            HistorySettingsView(settings: settings, clear: clearHistory)
                .tabItem { Label("History", systemImage: "chart.bar") }
        }
        .frame(width: 540, height: 600)
    }
}

private struct GeneralSettingsView: View {
    @Bindable var settings: Preferences
    let status: RuntimeStatus
    @State private var loginError = false

    var body: some View {
        Form {
            Section("General") {
                Toggle("Open at login", isOn: openAtLogin)
                if status.loginStatus == .requiresApproval {
                    Text("Allow PíoPío in System Settings → General → Login Items.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if loginError {
                    Text("macOS did not accept the change. Try again from System Settings → General → Login Items.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Picker("Menu bar icon", selection: $settings.menuBarIcon) {
                    ForEach(MenuBarIcon.allCases) { icon in
                        Label(icon.title, systemImage: icon.symbolName(active: true)).tag(icon)
                    }
                }
                Toggle("Show the time left next to the menu bar icon", isOn: $settings.showCountdown)
                    .disabled(settings.menuBarIcon == .countdownOnly)
                Toggle("Notify me when a session ends", isOn: $settings.notifyOnEnd)
                Toggle("Resume the last session when PíoPío opens", isOn: $settings.restoreLastSession)
                Toggle("Allow the display to sleep", isOn: $settings.allowDisplaySleep)
            }

            Section {
                Toggle("Simulate cursor activity", isOn: $settings.jiggleEnabled)
                SecondsField(title: "Every",
                             value: seconds(\.jiggleInterval, in: Preferences.intervalRange),
                             range: Preferences.intervalRange, step: 5)
                SecondsField(title: "After inactivity of",
                             value: seconds(\.idleThreshold, in: Preferences.thresholdRange),
                             range: Preferences.thresholdRange, step: 10,
                             zeroLabel: "Immediately")
            } header: {
                Text("Cursor activity")
            } footer: {
                Text("The pointer moves 1 px and straight back, only after you have been idle for the time above, and never within 2 s of real input.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Battery") {
                Toggle("Stop when the Mac switches to battery power", isOn: $settings.stopOnBattery)
                Toggle("Stop when the battery runs low", isOn: $settings.stopBelowEnabled)
                    .disabled(settings.stopOnBattery)
                if settings.stopBelowEnabled && !settings.stopOnBattery {
                    Stepper(value: $settings.stopBelowLevel, in: Preferences.batteryLevelRange, step: 5) {
                        Text("At \(settings.stopBelowLevel.formatted(.percent)) or less")
                    }
                }
            }

            Section {
                Picker("Shortcut", selection: $settings.hotKey) {
                    ForEach(HotKeyPreset.allCases) { preset in
                        if preset == .off {
                            Text("None").tag(preset)
                        } else {
                            Text(verbatim: preset.symbol).tag(preset)
                        }
                    }
                }
                if !status.hotKeyAvailable && settings.hotKey != .off {
                    Label("Another app is already using this shortcut. Pick a different one.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Emergency stop")
            } footer: {
                Text("Stops the session and the cursor helper from any app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        // The window stays open while the user approves the login item in System
        // Settings, so refresh when the app becomes active again, not only on appear.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status.loginStatus = SMAppService.mainApp.status
        }
    }

    private func seconds(_ keyPath: ReferenceWritableKeyPath<Preferences, TimeInterval>,
                         in range: ClosedRange<TimeInterval>) -> Binding<Int> {
        Binding(
            get: { Int(settings[keyPath: keyPath]) },
            set: { settings[keyPath: keyPath] = TimeInterval($0).clamped(to: range) })
    }

    /// Always shows what macOS reports, so a refused change does not leave the switch in the wrong
    /// position.
    private var openAtLogin: Binding<Bool> {
        Binding(
            get: { status.loginStatus == .enabled },
            set: { enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    loginError = false
                } catch {
                    loginError = true
                }
                status.loginStatus = SMAppService.mainApp.status
            })
    }
}

/// A number of seconds, typed or stepped, with a readable hint ("= 1 min 30 s").
private struct SecondsField: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<TimeInterval>
    let step: Int
    var zeroLabel: LocalizedStringKey?

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                if value == 0, let zeroLabel {
                    Text(zeroLabel).foregroundStyle(.secondary)
                } else {
                    Text(verbatim: DurationText.short(TimeInterval(value))).foregroundStyle(.secondary)
                }
                TextField(title, value: $value, format: .number)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 64)
                Text("s")
                Stepper(title, value: $value, in: Int(range.lowerBound)...Int(range.upperBound), step: step)
                    .labelsHidden()
            }
        } label: {
            Text(title)
        }
    }
}

extension MenuBarIcon {
    var title: LocalizedStringKey {
        switch self {
        case .bird: "Bird"
        case .birdCircle: "Bird in a circle"
        case .egg: "Egg"
        case .dot: "Dot"
        case .countdownOnly: "Time left only"
        }
    }
}
