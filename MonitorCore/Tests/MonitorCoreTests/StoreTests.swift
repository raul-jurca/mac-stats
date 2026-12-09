import Observation
import Synchronization
import Testing
@testable import MonitorCore

@MainActor @Suite struct StoreTests {
    func cpu(_ total: Double) -> CPUUsage {
        CPUUsage(total: CPULoad(user: total, system: 0), cores: [])
    }

    @Test func fastReadingUpdatesValuesAndHistory() {
        let store = Store(historyLength: 3)
        for value in [0.1, 0.2, 0.3, 0.4] {
            store.apply(.fast(FastReading(cpu: cpu(value), memory: nil, network: nil)))
        }
        #expect(store.cpu?.total.total == 0.4)
        #expect(store.cpuHistory.elements == [0.2, 0.3, 0.4])
    }

    @Test func appHistoryFollowsAppsAndDropsThoseThatQuit() {
        let store = Store(historyLength: 5)
        func snapshot(_ apps: [(String, Double)]) -> Reading {
            .processes(ProcessSnapshot(processes: [], apps: apps.map { id, cores in
                AppUsage(id: id, name: id, bundlePath: nil, pids: [1], cpuCores: cores, memory: 0, threads: 0,
                         diskReadPerSecond: 0, diskWritePerSecond: 0, watts: 0, impact: 0)
            }, unreadableCount: 0))
        }
        store.apply(snapshot([("A", 0.5), ("B", 1)]))
        store.apply(snapshot([("A", 0.7)]))
        #expect(store.appCPUHistory["A"]?.elements == [0.5, 0.7])
        #expect(store.appCPUHistory["B"] == nil)
        #expect(store.processes?.apps.map(\.id) == ["A"])
    }

    @Test func unchangedValueDoesNotNotifyObservers() {
        let store = Store(historyLength: 3)
        let battery = SlowReading(battery: nil, storage: StorageUsage(total: 10, available: 5), gpu: nil)
        store.apply(.slow(battery))
        let notified = Atomic(false)
        withObservationTracking { _ = store.storage } onChange: { notified.store(true, ordering: .relaxed) }
        store.apply(.slow(battery))
        let notifiedByEqualValue = notified.load(ordering: .relaxed)
        #expect(!notifiedByEqualValue)
        store.apply(.slow(SlowReading(battery: nil, storage: StorageUsage(total: 10, available: 4), gpu: nil)))
        let notifiedByNewValue = notified.load(ordering: .relaxed)
        #expect(notifiedByNewValue)
    }

    @Test func missingSensorsClearTheReadingInsteadOfKeepingStaleValues() {
        let store = Store(historyLength: 3)
        store.apply(.sensors(SensorReadings(temperatures: [TemperatureReading(key: "Tg01", category: .gpu, celsius: 40)], fans: [])))
        store.apply(.sensors(nil))
        #expect(store.sensors == nil)
    }
}
