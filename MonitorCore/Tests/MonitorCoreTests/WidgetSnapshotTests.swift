import Foundation
import Testing
@testable import MonitorCore

@Suite struct WidgetSnapshotTests {
    func app(_ name: String, _ cores: Double) -> AppUsage {
        AppUsage(id: name, name: name, bundlePath: nil, pids: [1], cpuCores: cores, memory: 0, threads: 0,
                 diskReadPerSecond: 0, diskWritePerSecond: 0, watts: 0, impact: 0)
    }

    @Test func snapshotKeepsFractionsMemoryTemperatureAndTopSevenAppsByProcessor() {
        let values = MetricValues(cpu: CPUUsage(total: CPULoad(user: 0.37, system: 0), cores: []),
                                  gpu: GPUUsage(fraction: 0.22),
                                  sensors: SensorReadings(temperatures: [TemperatureReading(key: "Tp1", category: .cpu, celsius: 58)], fans: []))
        let apps = (1...9).map { app("A\($0)", Double($0) / 10) }
        let snapshot = WidgetSnapshot(values: values, apps: apps, context: AppContext(coreCount: 10, totalMemory: 16 << 30),
                                      date: Date(timeIntervalSince1970: 100))
        #expect(snapshot.fractions[.cpu] == 0.37)
        #expect(snapshot.fractions[.gpu] == 0.22)
        #expect(snapshot.fractions[.battery] == nil)
        #expect(snapshot.temperature == 58)
        #expect(snapshot.topApps.map(\.name) == ["A9", "A8", "A7", "A6", "A5", "A4", "A3"])
        #expect(snapshot.topApps.first?.cpuShare == 0.09)
    }

    @Test func snapshotRoundTripsThroughJSON() throws {
        let snapshot = WidgetSnapshot(date: Date(timeIntervalSince1970: 5), fractions: [.cpu: 0.5, .battery: 0.8],
                                      memoryUsed: 10, memoryTotal: 20, temperature: 41,
                                      topApps: [.init(name: "Mail", cpuShare: 0.01)])
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(WidgetSnapshot.self, from: data) == snapshot)
    }

    @Test func refreshPolicyAllowsAtMostOneReloadPerInterval() {
        let policy = WidgetRefreshPolicy(minimumInterval: 1800)
        let start = Date(timeIntervalSince1970: 0)
        #expect(policy.shouldRefresh(last: nil, now: start))
        #expect(!policy.shouldRefresh(last: start, now: start.addingTimeInterval(1799)))
        #expect(policy.shouldRefresh(last: start, now: start.addingTimeInterval(1800)))
        // 48 reloads a day: inside WidgetKit's typical 40-70 daily budget.
        #expect(policy.reloadsPerDay == 48)
    }

    @Test func storeWritesAndReadsTheSharedFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = WidgetSnapshotStore(directory: dir)
        let snapshot = WidgetSnapshot(date: Date(timeIntervalSince1970: 9), fractions: [.memory: 0.7], memoryUsed: nil,
                                      memoryTotal: nil, temperature: nil, topApps: [])
        try store.write(snapshot)
        #expect(store.read() == snapshot)
        try? FileManager.default.removeItem(at: dir)
    }
}
