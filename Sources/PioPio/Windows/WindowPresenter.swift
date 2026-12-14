import AppKit
import SwiftUI

/// Shows SwiftUI views in reusable AppKit windows. A menu bar app has no scenes of its own.
@MainActor
final class WindowPresenter {
    enum ID: String {
        case settings, customSession, onboarding
    }

    private var windows: [ID: NSWindow] = [:]

    func show(_ id: ID, title: String, @ViewBuilder content: () -> some View) {
        let window = windows[id] ?? makeWindow()
        window.title = title
        // A fresh view every time, so it starts from the current state.
        window.contentViewController = NSHostingController(rootView: content())
        if windows[id] == nil { window.center() }
        windows[id] = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func close(_ id: ID) {
        windows[id]?.close()
    }

    func isVisible(_ id: ID) -> Bool {
        windows[id]?.isVisible ?? false
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        return window
    }
}
