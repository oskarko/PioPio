import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let settings = Settings()
    private let blocker = SleepBlocker()
    private let jiggler = CursorJiggler()
    private var hotKey: HotKey?

    private var isActive = false
    private var sessionEnd: Date?          // nil while active = no time limit
    private var sessionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        jiggler.onStateChange = { [weak self] _ in self?.updateIcon() }
        // ⌃⌥⌘S: emergency stop, always available.
        hotKey = HotKey(keyCode: kVK_ANSI_S, modifiers: controlKey | optionKey | cmdKey) { [weak self] in
            self?.stopSession()
        }
        updateIcon()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopSession()
    }

    // MARK: - Session

    private func startSession(duration: TimeInterval?) {
        stopSession()
        isActive = true
        blocker.start(allowDisplaySleep: settings.allowDisplaySleep)
        if let duration {
            let end = Date().addingTimeInterval(duration)
            sessionEnd = end
            let t = Timer(fire: end, interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.stopSession() }
            }
            RunLoop.main.add(t, forMode: .common)
            sessionTimer = t
        }
        applyJiggleSettings()
        updateIcon()
    }

    private func stopSession() {
        sessionTimer?.invalidate()
        sessionTimer = nil
        sessionEnd = nil
        jiggler.stop()
        blocker.stop()
        isActive = false
        updateIcon()
    }

    private func applyJiggleSettings() {
        jiggler.interval = settings.jiggleInterval
        jiggler.idleThreshold = settings.idleThreshold
        if isActive && settings.jiggleEnabled {
            if !AXIsProcessTrusted() { requestAccessibility() }
            jiggler.start()
        } else {
            jiggler.stop()
        }
    }

    private func requestAccessibility() {
        let key = "AXTrustedCheckOptionPrompt" // value of kAXTrustedCheckOptionPrompt (the C global is not concurrency-safe in Swift 6)
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: - Status item

    private func updateIcon() {
        let name = isActive ? "bird.fill" : "bird"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "PíoPío")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = statusText()
    }

    private func statusText() -> String {
        guard isActive else { return "PíoPío: inactivo" }
        if let end = sessionEnd {
            return "Activo hasta las \(end.formatted(date: .omitted, time: .shortened))"
        }
        return "Activo indefinidamente"
    }

    private func cursorText() -> String? {
        switch jiggler.state {
        case .off: return nil
        case .waiting(let remaining):
            return settings.idleThreshold == 0
                ? "Cursor: en pausa mientras usas el Mac"
                : "Cursor: en espera (te veo activo; actúa en \(remaining) s)"
        case .active: return "Cursor: simulando actividad cada \(label(seconds: settings.jiggleInterval))"
        case .needsPermission: return "Cursor: falta permiso de Accesibilidad"
        }
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(info(statusText()))
        if let cursor = cursorText() { menu.addItem(info(cursor)) }
        if jiggler.state == .needsPermission {
            menu.addItem(ActionItem("Abrir ajustes de Accesibilidad…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            })
        }
        menu.addItem(.separator())

        if isActive {
            menu.addItem(ActionItem("Detener   (⌃⌥⌘S)") { [weak self] in self?.stopSession() })
        } else {
            menu.addItem(ActionItem("Activar indefinidamente") { [weak self] in self?.startSession(duration: nil) })
        }
        let durations: [TimeInterval] = [15 * 60, 30 * 60, 3600, 2 * 3600, 4 * 3600, 8 * 3600]
        menu.addItem(submenu(isActive ? "Reiniciar durante" : "Activar durante",
                             durations.map { d in ActionItem(label(seconds: d)) { [weak self] in self?.startSession(duration: d) } }))
        menu.addItem(.separator())

        menu.addItem(ActionItem("Permitir que la pantalla se apague", checked: settings.allowDisplaySleep) { [weak self] in
            guard let self else { return }
            settings.allowDisplaySleep.toggle()
            if isActive { blocker.start(allowDisplaySleep: settings.allowDisplaySleep) }
        })
        menu.addItem(ActionItem("Simular actividad del cursor", checked: settings.jiggleEnabled) { [weak self] in
            guard let self else { return }
            settings.jiggleEnabled.toggle()
            applyJiggleSettings()
        })
        let intervals: [TimeInterval] = [10, 30, 60, 120, 300]
        menu.addItem(submenu("Cada", intervals.map { s in
            ActionItem(label(seconds: s), checked: settings.jiggleInterval == s) { [weak self] in
                self?.settings.jiggleInterval = s
                self?.jiggler.interval = s
            }
        }))
        let thresholds: [TimeInterval] = [0, 30, 60, 120, 300, 600]
        menu.addItem(submenu("Tras inactividad de", thresholds.map { s in
            ActionItem(s == 0 ? "Inmediatamente" : label(seconds: s), checked: settings.idleThreshold == s) { [weak self] in
                self?.settings.idleThreshold = s
                self?.applyJiggleSettings()
            }
        }))
        menu.addItem(.separator())

        let loginEnabled = SMAppService.mainApp.status == .enabled
        menu.addItem(ActionItem("Abrir al iniciar sesión", checked: loginEnabled) {
            do {
                if loginEnabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
            } catch {
                NSSound.beep()
            }
        })
        menu.addItem(ActionItem("Salir de PíoPío", key: "q") { NSApp.terminate(nil) })
    }

    private func info(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        items.forEach(sub.addItem)
        item.submenu = sub
        return item
    }

    private func label(seconds: TimeInterval) -> String {
        let s = Int(seconds)
        if s < 60 { return "\(s) s" }
        if s < 3600 { return "\(s / 60) min" }
        return "\(s / 3600) h"
    }
}

/// NSMenuItem that runs a closure.
@MainActor
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, checked: Bool = false, key: String = "", _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        state = checked ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func fire() { handler() }
}
