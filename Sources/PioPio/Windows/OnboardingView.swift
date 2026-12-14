import AppKit
import ApplicationServices
import SwiftUI

/// Explains the Accessibility permission before the cursor helper needs it, and notices the
/// moment it is granted.
struct OnboardingView: View {
    let done: () -> Void
    @State private var trusted = AXIsProcessTrusted()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Let PíoPío move the cursor")
                        .font(.title2.bold())
                    Text("To simulate activity, PíoPío moves the pointer 1 pixel and straight back while you are away. macOS asks for the Accessibility permission for any app that does this.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("It only acts after the idle time you chose, and stops the moment you touch the mouse or keyboard.",
                      systemImage: "hand.raised")
                Label("It never reads what you type or what is on screen.", systemImage: "eye.slash")
                Label("Keeping the Mac awake works without this permission.", systemImage: "moon.zzz")
            }
            .fixedSize(horizontal: false, vertical: true)

            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. Click **Open System Settings**.")
                    Text("2. Turn on **PíoPío** in the Accessibility list. If it is not there, click **+** and choose it.")
                    Text("3. Come back: this window updates on its own.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(4)
            }

            HStack {
                if trusted {
                    Label("Permission granted", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Label("Waiting for permission…", systemImage: "clock")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if trusted {
                    Button("Done", action: done)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Not now", action: done)
                        .keyboardShortcut(.cancelAction)
                    Button("Open System Settings", action: openSettings)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 500)
        .task {
            // There is no notification for this permission, so check once a second.
            while !Task.isCancelled {
                trusted = AXIsProcessTrusted()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }
}
