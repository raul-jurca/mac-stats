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
        didSet { if windowState != oldValue { updateScheduler() } }
    }
    /// While the menu bar panel is open, every menu bar choice is read so each row shows a value.
    var panelOpen = false {
        didSet { if panelOpen != oldValue { updateScheduler() } }
    }
    private(set) var launchAtLogin: Bool

    @ObservationIgnored private let preferencesStore = PreferencesStore()
    @ObservationIgnored private var scheduler: Scheduler?

    init() {
        preferences = PreferencesStore().load()
        launchAtLogin = SMAppService.mainApp.status == .enabled
        let store = store
        scheduler = Scheduler { reading in
            DispatchQueue.main.async { MainActor.assumeIsolated { store.apply(reading) } }
        }
        updateScheduler()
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
