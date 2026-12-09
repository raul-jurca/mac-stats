import Foundation
import MonitorCore
import WidgetKit

/// Writes the widget snapshot and asks WidgetKit to reload, at most every 30 minutes
/// (48 reloads a day, inside the system's budget) and only while a widget is on the desktop.
/// It uses its own samplers on a background queue, so widgets get app data even when the
/// window is closed; a refresh costs roughly 1 s of wall time and a few milliseconds of processor.
final class WidgetSnapshotWriter: @unchecked Sendable {
    private let queue = DispatchQueue(label: "monitor.widgets", qos: .background)
    private let policy = WidgetRefreshPolicy()
    private let store: WidgetSnapshotStore?
    private var timer: DispatchSourceTimer?
    private var lastRefresh: Date?

    init() {
        let prefix = Bundle.main.object(forInfoDictionaryKey: "AppGroupTeamPrefix") as? String
        store = WidgetSnapshotStore.shared(teamPrefix: prefix)
    }

    func start() {
        guard store != nil else { return } // unsigned builds have no App Group: nothing to share
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 10, repeating: policy.minimumInterval, leeway: .seconds(300))
        timer.setEventHandler { [weak self] in self?.refreshIfWidgetsInstalled() }
        timer.resume()
        self.timer = timer
    }

    private func refreshIfWidgetsInstalled() {
        WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
            guard let self, case .success(let widgets) = result, !widgets.isEmpty else { return }
            self.queue.async { self.refresh() }
        }
    }

    private func refresh() {
        guard let store, policy.shouldRefresh(last: lastRefresh, now: .now) else { return }
        let readers = TierReaders.live()
        let processes = ProcessSampler()
        _ = processes.sample()
        let fast = readers.fast([.cpu, .memory, .network])
        let slow = readers.slow([.gpu, .battery, .storage])
        let sensors = readers.sensors()
        Thread.sleep(forTimeInterval: 1)
        let apps = processes.sample()?.apps ?? []
        let values = MetricValues(cpu: fast.cpu, memory: fast.memory, gpu: slow.gpu, battery: slow.battery,
                                  storage: slow.storage, network: fast.network, sensors: sensors)
        do {
            try store.write(WidgetSnapshot(values: values, apps: apps, context: .current))
            lastRefresh = .now
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            NSLog("Widget snapshot write failed: \(error.localizedDescription)")
        }
    }
}
