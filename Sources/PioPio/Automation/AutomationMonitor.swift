import AppKit
import CoreLocation
import CoreWLAN
import Darwin
import EventKit
import Observation
import PioPioCore

/// Watches the enabled automation rules and reports which of them match right now. It only
/// observes the Mac: it never sends anything anywhere.
@MainActor
@Observable
final class AutomationMonitor: NSObject {
    /// Why an automatic session is wanted, in the order the rules are listed in Settings.
    private(set) var reasons: [String] = []
    private(set) var calendarStatus = EKEventStore.authorizationStatus(for: .event)
    private(set) var locationStatus: CLAuthorizationStatus
    private(set) var currentNetwork: String?
    private(set) var cpuLoad: Double?
    private(set) var networkRate: Double?

    var isTriggered: Bool { !reasons.isEmpty }

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let settings: Preferences
    @ObservationIgnored private let eventStore = EKEventStore()
    @ObservationIgnored private let location = CLLocationManager()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observing = false
    @ObservationIgnored private var cpuMeter = SustainedThreshold(threshold: 50, sustain: 60)
    @ObservationIgnored private var networkMeter = SustainedThreshold(threshold: 500, sustain: 60)
    @ObservationIgnored private var lastCPUTicks: [UInt32]?
    @ObservationIgnored private var lastInterfaceBytes: [String: UInt32] = [:]
    @ObservationIgnored private var lastNetworkSample: Date?

    /// How often the rules that cannot be observed (processes, activity, schedule, Wi-Fi) are checked.
    static let pollInterval: TimeInterval = 10

    init(settings: Preferences) {
        self.settings = settings
        locationStatus = location.authorizationStatus
        super.init()
        location.delegate = self
    }

    /// Starts or stops watching to match the settings, then checks the rules once.
    func refresh() {
        let enabled = settings.anyRuleEnabled
        if enabled && timer == nil {
            let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.evaluate() }
            }
            timer.tolerance = 2
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !enabled {
            timer?.invalidate()
            timer = nil
        }
        if enabled != observing { observe(enabled) }
        if !settings.cpuRuleEnabled {
            cpuMeter.reset()
            lastCPUTicks = nil
            cpuLoad = nil
        }
        if !settings.networkRuleEnabled {
            networkMeter.reset()
            lastInterfaceBytes = [:]
            lastNetworkSample = nil
            networkRate = nil
        }
        cpuMeter.threshold = settings.cpuThreshold
        networkMeter.threshold = settings.networkThreshold
        evaluate()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if observing { observe(false) }
    }

    func evaluate() {
        var found: [String] = []
        let now = Date()
        if settings.appsRuleEnabled {
            let watched = Dictionary(settings.watchedApps.map { ($0.bundleID, $0.name) }, uniquingKeysWith: { a, _ in a })
            let running = NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier.flatMap { watched[$0] } }
            found += Array(Set(running)).sorted()
        }
        if settings.processRuleEnabled {
            let list = ProcessWatchList(settings.watchedProcesses)
            if !list.isEmpty, list.matches(runningNames: Self.runningProcessNames(), isAlive: Self.isAlive) {
                found.append(String(localized: "a watched process"))
            }
        }
        if settings.cpuRuleEnabled, let load = sampleCPU() {
            cpuLoad = load
            if cpuMeter.update(value: load, now: now) { found.append(String(localized: "busy CPU")) }
        }
        if settings.networkRuleEnabled, let rate = sampleNetwork(now: now) {
            networkRate = rate
            if networkMeter.update(value: rate, now: now) { found.append(String(localized: "busy network")) }
        }
        if settings.calendarRuleEnabled, let event = currentEvent(now: now) {
            found.append(event)
        }
        if settings.scheduleRuleEnabled, settings.scheduleRules.contains(now, calendar: .current) {
            found.append(String(localized: "schedule"))
        }
        if settings.displayRuleEnabled, Self.externalDisplayConnected() {
            found.append(String(localized: "external display"))
        }
        if settings.wifiRuleEnabled {
            let network = Self.currentSSID()
            if network != currentNetwork { currentNetwork = network }
            if let network, settings.wifiNetworks.contains(network) {
                found.append(network)
            }
        }
        let status = EKEventStore.authorizationStatus(for: .event)
        if status != calendarStatus { calendarStatus = status }
        if found != reasons {
            reasons = found
            onChange?()
        }
    }

    // MARK: - Permissions

    func requestCalendarAccess() async {
        _ = try? await eventStore.requestFullAccessToEvents()
        calendarStatus = EKEventStore.authorizationStatus(for: .event)
        eventStore.reset()
        evaluate()
    }

    /// Calendars that can hold events, grouped by account title, for the settings list.
    func calendars() -> [EKCalendar] {
        guard calendarStatus == .fullAccess else { return [] }
        return eventStore.calendars(for: .event)
            .sorted { ($0.source.title, $0.title) < ($1.source.title, $1.title) }
    }

    func requestLocationAccess() {
        location.requestWhenInUseAuthorization()
    }

    // MARK: - Observation

    private func observe(_ on: Bool) {
        observing = on
        let workspace = NSWorkspace.shared.notificationCenter
        if on {
            for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
                workspace.addObserver(self, selector: #selector(somethingChanged), name: name, object: nil)
            }
            NotificationCenter.default.addObserver(self, selector: #selector(somethingChanged),
                                                   name: NSApplication.didChangeScreenParametersNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(somethingChanged),
                                                   name: .EKEventStoreChanged, object: eventStore)
        } else {
            workspace.removeObserver(self)
            NotificationCenter.default.removeObserver(self)
        }
    }

    @objc private func somethingChanged() {
        evaluate()
    }

    // MARK: - Rules

    private static func runningProcessNames() -> Set<String> {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard filled > 0 else { return [] }
        var names = Set<String>()
        var buffer = [UInt8](repeating: 0, count: 256)
        for pid in pids.prefix(Int(filled)) where pid > 0 {
            let length = proc_name(pid, &buffer, UInt32(buffer.count))
            if length > 0 {
                names.insert(String(decoding: buffer.prefix(Int(length)), as: UTF8.self))
            }
        }
        return names
    }

    private static func isAlive(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }

    /// Percentage of all cores busy since the previous sample.
    private func sampleCPU() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let ticks = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3] // user, system, idle, nice
        defer { lastCPUTicks = ticks }
        guard let last = lastCPUTicks else { return nil }
        let delta = zip(ticks, last).map { Double($0 &- $1) }
        let total = delta.reduce(0, +)
        guard total > 0 else { return nil }
        return (total - delta[2]) / total * 100
    }

    /// KB/s received and sent over every interface except loopback since the previous sample.
    private func sampleNetwork(now: Date) -> Double? {
        var bytes: [String: UInt32] = [:]
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  entry.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self).pointee
            else { continue }
            let name = String(cString: entry.ifa_name)
            // The 32-bit counters wrap; adding with overflow and subtracting the same way
            // below still gives the right delta between two samples.
            bytes[name, default: 0] &+= data.ifi_ibytes &+ data.ifi_obytes
        }
        defer {
            lastInterfaceBytes = bytes
            lastNetworkSample = now
        }
        guard let last = lastNetworkSample, now.timeIntervalSince(last) > 0.5 else { return nil }
        var delta: Double = 0
        for (name, value) in bytes {
            if let previous = lastInterfaceBytes[name] { delta += Double(value &- previous) }
        }
        return delta / 1024 / now.timeIntervalSince(last)
    }

    /// The title of an event happening now in a chosen calendar. All-day events and events that
    /// show the time as free do not count.
    private func currentEvent(now: Date) -> String? {
        guard calendarStatus == .fullAccess, !settings.watchedCalendars.isEmpty else { return nil }
        let chosen = Set(settings.watchedCalendars)
        let calendars = eventStore.calendars(for: .event).filter { chosen.contains($0.calendarIdentifier) }
        guard !calendars.isEmpty else { return nil }
        let predicate = eventStore.predicateForEvents(withStart: now.addingTimeInterval(-86_400),
                                                      end: now.addingTimeInterval(60), calendars: calendars)
        let event = eventStore.events(matching: predicate).first {
            !$0.isAllDay && $0.availability != .free && $0.startDate <= now && now < $0.endDate
        }
        guard let event else { return nil }
        let title = event.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? String(localized: "calendar event") : title
    }

    private static func externalDisplayConnected() -> Bool {
        NSScreen.screens.contains { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { return false }
            return CGDisplayIsBuiltin(number.uint32Value) == 0
        }
    }

    /// The Wi-Fi network name. macOS only gives it to apps allowed to use Location.
    private static func currentSSID() -> String? {
        CWWiFiClient.shared().interface()?.ssid()
    }
}

extension AutomationMonitor: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.locationStatus = status
            self.evaluate()
        }
    }
}
