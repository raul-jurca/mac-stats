import MonitorCore
import Observation
import ServiceManagement
import SwiftUI

/// Owns the engine for the app's lifetime: preferences, scheduler and store.
/// Every change to what is on screen goes through `demand`, so the scheduler only reads
/// what some view shows.
@MainActor @Observable
final class AppModel {
    let store = Store()
    var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            preferencesStore.save(preferences)
            updateScheduler()
        }
    }
    var windowState: WindowState = .closed {
        didSet {
            guard windowState != oldValue else { return }
            if windowState == .closed { appSearch = "" } // a new window starts with the whole list
            updateScheduler()
        }
    }
    /// While the menu bar panel is open, every menu bar choice is read so each row shows a value.
    var panelOpen = false {
        didSet { if panelOpen != oldValue { updateScheduler() } }
    }
    private(set) var launchAtLogin: Bool
    /// Regular apps with a Dock presence, for the window header.
    private(set) var openAppCount = 0

    /// The app list's search text. Kept here, not in the view, because a hidden window drops its views.
    var appSearch = ""

    /// The apps the list shows, in its order.
    var listedApps: [AppUsage] {
        AppListQuery(sort: preferences.appSort, search: appSearch).apply(to: store.processes?.apps ?? [])
    }

    /// The app picked in the list; nil means "the first one listed". A search that hides the
    /// picked app shows its first match instead, and clearing the search brings the pick back.
    var selectedApp: String?

    func selectedAppID(in apps: [AppUsage]) -> String? {
        if let selectedApp, apps.contains(where: { $0.id == selectedApp }) { return selectedApp }
        return apps.first?.id
    }

    /// True while the window is hidden and the user asked to pause.
    var isPaused: Bool { windowState == .hidden && preferences.pauseWhenHidden }

    @ObservationIgnored private let preferencesStore = PreferencesStore()
    @ObservationIgnored private var scheduler: Scheduler?
    @ObservationIgnored private let widgetWriter = WidgetSnapshotWriter()

    init() {
        preferences = PreferencesStore().load()
        launchAtLogin = SMAppService.mainApp.status == .enabled
        let store = store
        var readers = TierReaders.live()
        #if DEBUG
        // Debug: `--simulate-missing-sensors` behaves like a Mac without SMC sensors or a battery.
        if ProcessInfo.processInfo.arguments.contains("--simulate-missing-sensors") {
            let slow = readers.slow
            readers.sensors = { nil }
            readers.slow = { metrics in var reading = slow(metrics); reading.battery = nil; return reading }
        }
        #endif
        scheduler = Scheduler(readers: readers) { reading in
            DispatchQueue.main.async { MainActor.assumeIsolated { store.apply(reading) } }
        }
        updateScheduler()
        widgetWriter.start()
        refreshOpenAppCount()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshOpenAppCount() }
            }
        }
    }

    private func refreshOpenAppCount() {
        openAppCount = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.count
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Launch at login change failed: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func updateScheduler() {
        var demand = Demand(preferences: preferences, window: windowState)
        if panelOpen { demand.menuBar.formUnion(Metric.menuBarChoices) }
        scheduler?.update(demand, fastInterval: preferences.fastInterval)
    }
}
