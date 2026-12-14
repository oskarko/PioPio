import AppKit
import ApplicationServices
import PioPioCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let settings = Preferences()
    private let status = RuntimeStatus()
    private let blocker = SleepBlocker()
    private let jiggler = CursorJiggler()
    private let notifier = Notifier()
    private let windows = WindowPresenter()
    private var hotKey: HotKey?
    private var batteryGuard = BatteryGuard(rule: BatteryRule())

    private var isActive = false
    private var sessionEnd: Date?          // nil while active = no time limit
    private var tickTimer: Timer?
    private var ticks = 0
    /// The onboarding window opens on its own once per launch at most; after that only from the menu.
    private var onboardingShownAutomatically = false
    private var shownSymbol: String?
    /// While the session is locked the cursor helper pauses and the display may sleep:
    /// nobody is there to keep "present", and the lock screen should not stay lit.
    private var sessionLocked = false
    private var lastError: String?

    private enum EndReason {
        case user, finished, battery(BatteryStopReason), quit
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        jiggler.onStateChange = { [weak self] state in
            self?.updateStatusItem()
            if state == .needsPermission { self?.showOnboardingIfNeeded() }
        }
        notifier.setUp()
        notifier.onExtend = { [weak self] seconds in self?.startSession(duration: seconds) }
        settings.onChange = { [weak self] change in self?.settingsChanged(change) }
        registerHotKey()
        // Locking the screen does not resign the console session, so the workspace
        // notifications alone miss the normal lock (shortcut, Apple menu, lid). The
        // distributed screenIsLocked/screenIsUnlocked pair covers it; the workspace
        // pair covers fast user switching.
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(sessionDidResignActive),
                              name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionDidBecomeActive),
                              name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        let distributed = DistributedNotificationCenter.default()
        // deliverImmediately: AppKit may otherwise suspend distributed notifications
        // while this menu bar app is inactive, which is almost always.
        distributed.addObserver(self, selector: #selector(sessionDidResignActive),
                                name: Notification.Name("com.apple.screenIsLocked"), object: nil,
                                suspensionBehavior: .deliverImmediately)
        distributed.addObserver(self, selector: #selector(sessionDidBecomeActive),
                                name: Notification.Name("com.apple.screenIsUnlocked"), object: nil,
                                suspensionBehavior: .deliverImmediately)
        sessionLocked = Self.screenIsLocked()

        if settings.restoreLastSession, let resume = settings.savedSession?.resume(now: Date()) {
            switch resume {
            case .indefinite: startSession(duration: nil)
            case .timed(let remaining): startSession(duration: remaining)
            }
        } else {
            settings.savedSession = nil
        }
        updateStatusItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        endSession(.quit)
        hotKey?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
    }

    private static func screenIsLocked() -> Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return session["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    @objc private func sessionDidResignActive() {
        sessionLocked = true
        jiggler.stop()
        if isActive { reapplyBlocker() }
        updateStatusItem()
    }

    @objc private func sessionDidBecomeActive() {
        sessionLocked = false
        if isActive {
            reapplyBlocker()
            applyCursorSettings()
        }
        updateStatusItem()
    }

    /// Re-creates the power assertion for the current lock/display settings, and says so
    /// in the menu if IOKit refuses instead of leaving a session that only looks awake.
    private func reapplyBlocker() {
        if blocker.start(allowDisplaySleep: settings.allowDisplaySleep || sessionLocked) {
            lastError = nil
        } else {
            // The previous assertion is still held, so the Mac stays awake; only the
            // display behaviour could not be switched.
            lastError = String(localized: "Could not change whether the display can sleep; keeping the previous setting.")
        }
    }

    // MARK: - Session

    private func startSession(duration: TimeInterval?) {
        if isActive { endSession(.quit) }   // restarting: no notification, saved session replaced below
        guard blocker.start(allowDisplaySleep: settings.allowDisplaySleep || sessionLocked) else {
            lastError = String(localized: "macOS refused to keep the Mac awake. Try again.")
            settings.savedSession = nil
            updateStatusItem()
            NSSound.beep()
            return
        }
        lastError = nil
        isActive = true
        sessionEnd = duration.map { Date().addingTimeInterval($0) }
        settings.savedSession = SavedSession(end: sessionEnd)
        batteryGuard.begin(rule: settings.batteryRule, with: PowerSource.snapshot())
        // Both timed sessions and battery stops can notify, so ask on any session start.
        if settings.notifyOnEnd { notifier.requestAuthorization() }

        ticks = 0
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer

        applyCursorSettings()
        updateStatusItem()
    }

    private func endSession(_ reason: EndReason) {
        guard isActive else { return }
        lastError = nil
        let wasTimed = sessionEnd != nil
        tickTimer?.invalidate()
        tickTimer = nil
        sessionEnd = nil
        jiggler.stop()
        blocker.stop()
        isActive = false

        switch reason {
        case .quit:
            break   // keep the saved session, so it can be resumed on the next launch
        case .user:
            settings.savedSession = nil
        case .finished:
            settings.savedSession = nil
            if wasTimed && settings.notifyOnEnd { notifier.sessionEnded() }
        case .battery(let why):
            settings.savedSession = nil
            if settings.notifyOnEnd { notifier.stoppedByBattery(why) }
        }
        updateStatusItem()
    }

    /// Once a second while a session runs: end of a timed session, countdown, battery rule.
    private func tick() {
        if let end = sessionEnd, end <= Date() {
            endSession(.finished)
            return
        }
        ticks += 1
        if settings.batteryRule.isEnabled, ticks % 10 == 0,
           let reason = batteryGuard.check(PowerSource.snapshot()) {
            endSession(.battery(reason))
            return
        }
        if settings.showCountdown && sessionEnd != nil { updateStatusItem() }
    }

    private func applyCursorSettings() {
        guard isActive && settings.jiggleEnabled && !sessionLocked else {
            jiggler.stop()
            return
        }
        jiggler.start(interval: settings.jiggleInterval, idleThreshold: settings.idleThreshold)
    }

    private func settingsChanged(_ change: Preferences.Change) {
        switch change {
        case .displaySleep:
            if isActive { reapplyBlocker() }
        case .cursor:
            applyCursorSettings()
            if settings.jiggleEnabled && isActive { showOnboardingIfNeeded() }
        case .hotKey:
            registerHotKey()
        case .battery:
            if isActive { batteryGuard.begin(rule: settings.batteryRule, with: PowerSource.snapshot()) }
        case .statusItem, .other:
            break
        }
        updateStatusItem()
    }

    private func registerHotKey() {
        hotKey?.invalidate()
        hotKey = HotKey(preset: settings.hotKey) { [weak self] in self?.endSession(.user) }
        status.hotKeyAvailable = settings.hotKey == .off || hotKey != nil
    }

    // MARK: - Windows

    /// Opens the permission window by itself only the first time it is needed in this launch, so
    /// changing cursor settings while the permission is missing does not keep stealing focus.
    private func showOnboardingIfNeeded() {
        guard !onboardingShownAutomatically, !AXIsProcessTrusted(), !windows.isVisible(.onboarding)
        else { return }
        onboardingShownAutomatically = true
        showOnboarding()
    }

    private func showOnboarding() {
        windows.show(.onboarding, title: String(localized: "Cursor activity")) {
            OnboardingView { [weak self] in self?.windows.close(.onboarding) }
        }
    }

    private func showSettings() {
        status.loginStatus = SMAppService.mainApp.status
        windows.show(.settings, title: String(localized: "PíoPío Settings")) {
            SettingsView(settings: settings, status: status)
        }
    }

    private func showCustomSession() {
        windows.show(.customSession, title: String(localized: "Custom session")) {
            CustomSessionView(initial: settings.lastCustomDuration) { [weak self] duration in
                self?.settings.lastCustomDuration = duration
                self?.windows.close(.customSession)
                self?.startSession(duration: duration)
            } cancel: { [weak self] in
                self?.windows.close(.customSession)
            }
        }
    }

    // MARK: - Status item

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        let symbol = isActive ? "bird.fill" : "bird"
        if symbol != shownSymbol {   // called every second with the countdown: only swap when needed
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: String(localized: "PíoPío"))
            image?.isTemplate = true
            button.image = image
            shownSymbol = symbol
        }
        if settings.showCountdown, let end = sessionEnd {
            button.title = " " + DurationText.countdown(end.timeIntervalSinceNow)
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
        button.toolTip = statusText()
    }

    private func statusText() -> String {
        guard isActive else { return String(localized: "PíoPío is off") }
        if let end = sessionEnd {
            let time = end.formatted(date: .omitted, time: .shortened)
            let left = DurationText.short(max(60, end.timeIntervalSinceNow.rounded(.up)))
            return String(localized: "Awake until \(time) (\(left) left)")
        }
        return String(localized: "Awake indefinitely")
    }

    private func cursorText() -> String? {
        if isActive && settings.jiggleEnabled && sessionLocked {
            return String(localized: "Cursor: paused while the Mac is locked")
        }
        switch jiggler.state {
        case .off:
            return nil
        case .waiting(let remaining):
            return settings.idleThreshold == 0
                ? String(localized: "Cursor: paused while you use the Mac")
                : String(localized: "Cursor: waiting, you seem active (acts in \(DurationText.short(TimeInterval(remaining))))")
        case .active:
            return String(localized: "Cursor: simulating activity every \(DurationText.short(settings.jiggleInterval))")
        case .needsPermission:
            return String(localized: "Cursor: Accessibility permission missing")
        }
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        status.loginStatus = SMAppService.mainApp.status
        menu.removeAllItems()

        menu.addItem(.info(statusText()))
        if let cursor = cursorText() { menu.addItem(.info(cursor)) }
        if let lastError { menu.addItem(.info("⚠︎ " + lastError)) }
        if jiggler.state == .needsPermission {
            menu.addItem(ActionItem(String(localized: "Allow Cursor Control…")) { [weak self] in
                self?.showOnboarding()
            })
        }
        menu.addItem(.separator())

        if isActive {
            let preset = settings.hotKey
            menu.addItem(ActionItem(String(localized: "Stop"), key: status.hotKeyAvailable ? preset.keyEquivalent : "",
                                    modifiers: [.control, .option, .command]) { [weak self] in
                self?.endSession(.user)
            })
        } else {
            menu.addItem(ActionItem(String(localized: "Keep Awake Indefinitely")) { [weak self] in
                self?.startSession(duration: nil)
            })
        }
        let durations: [TimeInterval] = [15 * 60, 30 * 60, 3600, 2 * 3600, 4 * 3600, 8 * 3600]
        var durationItems: [NSMenuItem] = durations.map { d in
            ActionItem(DurationText.short(d)) { [weak self] in self?.startSession(duration: d) }
        }
        durationItems.append(.separator())
        durationItems.append(ActionItem(String(localized: "Custom…")) { [weak self] in self?.showCustomSession() })
        menu.addItem(.submenu(isActive ? String(localized: "Restart For") : String(localized: "Keep Awake For"),
                              durationItems))
        menu.addItem(.separator())

        menu.addItem(ActionItem(String(localized: "Allow Display to Sleep"), checked: settings.allowDisplaySleep) {
            [weak self] in self?.settings.allowDisplaySleep.toggle()
        })
        menu.addItem(ActionItem(String(localized: "Simulate Cursor Activity"), checked: settings.jiggleEnabled) {
            [weak self] in self?.settings.jiggleEnabled.toggle()
        })
        menu.addItem(.submenu(String(localized: "Every"), choiceItems(
            values: [10, 30, 60, 120, 300], current: settings.jiggleInterval,
            set: { [weak self] in self?.settings.jiggleInterval = $0 })))
        menu.addItem(.submenu(String(localized: "After Inactivity Of"), choiceItems(
            values: [0, 30, 60, 120, 300, 600], current: settings.idleThreshold,
            set: { [weak self] in self?.settings.idleThreshold = $0 })))
        menu.addItem(.separator())

        let loginEnabled = SMAppService.mainApp.status == .enabled
        menu.addItem(ActionItem(String(localized: "Open at Login"), checked: loginEnabled) { [weak self] in
            do {
                if loginEnabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
            } catch {
                NSSound.beep()
                NSApp.activate()
                let alert = NSAlert()
                alert.messageText = String(localized: "Open at Login")
                alert.informativeText = String(localized: "macOS did not accept the change. Try again from System Settings → General → Login Items.")
                alert.runModal()
            }
            self?.status.loginStatus = SMAppService.mainApp.status
        })
        menu.addItem(ActionItem(String(localized: "Settings…"), key: ",") { [weak self] in self?.showSettings() })
        menu.addItem(.separator())
        menu.addItem(ActionItem(String(localized: "Quit PíoPío"), key: "q") { NSApp.terminate(nil) })
    }

    /// Preset values, the current custom value if it is not a preset, and "Custom…".
    private func choiceItems(values: [TimeInterval], current: TimeInterval,
                             set: @escaping (TimeInterval) -> Void) -> [NSMenuItem] {
        func title(_ seconds: TimeInterval) -> String {
            seconds == 0 ? String(localized: "Immediately") : DurationText.short(seconds)
        }
        var items: [NSMenuItem] = values.map { value in
            ActionItem(title(value), checked: current == value) { set(value) }
        }
        if !values.contains(current) {
            items.append(ActionItem(title(current), checked: true) {})
        }
        items.append(.separator())
        items.append(ActionItem(String(localized: "Custom…")) { [weak self] in self?.showSettings() })
        return items
    }
}
