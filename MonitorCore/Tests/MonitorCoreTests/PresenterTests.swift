import Foundation
import Testing
@testable import MonitorCore

@Suite struct PresenterTests {
    let en = Locale(identifier: "en_US")
    let ro = Locale(identifier: "ro_RO")

    var values: MetricValues {
        MetricValues(
            cpu: CPUUsage(total: CPULoad(user: 0.3, system: 0.07), cores: []),
            memory: MemoryUsage(pages: VMPageCounts(pageSize: 1 << 20, internalPages: 11469, purgeable: 0, external: 0,
                                                   wired: 0, compressor: 0, free: 0), totalBytes: 16 << 30),
            gpu: GPUUsage(fraction: 0.22),
            battery: nil,
            storage: StorageUsage(total: 1000 << 30, available: 688 << 30),
            network: NetworkRate(bytesInPerSecond: 4_400_000, bytesOutPerSecond: 0),
            sensors: SensorReadings(temperatures: [TemperatureReading(key: "Tp1i", category: .cpu, celsius: 58.4)],
                                    fans: [FanReading(index: 0, rpm: 1850, minRPM: 1350, maxRPM: 5777)]))
    }

    @Test func fractionsDriveTheBars() {
        #expect(values.fraction(.cpu) == 0.37)
        #expect(values.fraction(.gpu) == 0.22)
        #expect(values.fraction(.battery) == nil)
        #expect(values.fraction(.storage) == 0.312)
        #expect(values.fraction(.temperature) == 0.584) // of 100 °C
        #expect(values.fraction(.fans).map { ($0 * 1000).rounded() / 1000 } == 0.32) // of max rpm
    }

    @Test func valuesAreFormattedPerLocale() {
        #expect(values.text(.cpu, locale: en) == "37%")
        #expect(values.text(.memory, locale: en) == "11.2 GB")
        #expect(values.text(.memory, locale: ro) == "11,2 GB")
        #expect(values.text(.temperature, locale: ro) == "58 °C")
        #expect(values.text(.network, locale: ro) == "4,2 MB/s")
        #expect(values.text(.storage, locale: en) == "312 GB")
        #expect(values.text(.fans, locale: en) == "1,850 rpm")
        #expect(values.text(.battery, locale: en) == "—")
    }

    @Test func menuBarShowsShortLabelAndPercentInDesignOrder() {
        let prefs = Preferences(menuBar: [.battery, .cpu, .gpu])
        let items = values.menuBarItems(prefs)
        #expect(items.map(\.short) == ["CPU", "GPU", "BAT"])
        #expect(items.map(\.percent) == ["37%", "22%", "—"])
    }

    @Test func percentFormattingIsLocaleAware() {
        #expect(Format.percent(0.37) == "37%")
        #expect(Format.decimal(11.25, digits: 1, locale: ro) == "11,3")
        #expect(Format.decimal(1850, digits: 0, locale: en) == "1,850")
    }
}

@Suite struct InfoBarTests {
    @Test func itemsFollowTheChosenMetricsInOrderWithValueAndBar() {
        let values = MetricValues(cpu: CPUUsage(total: CPULoad(user: 0.5, system: 0), cores: []), gpu: GPUUsage(fraction: 0.1))
        let items = values.infoBarItems(Preferences(windowBar: [.gpu, .cpu, .fans]), locale: Locale(identifier: "en_US"))
        #expect(items.map(\.metric) == [.cpu, .gpu, .fans])
        #expect(items.map(\.text) == ["50%", "10%", "—"])
        #expect(items.map(\.fraction) == [0.5, 0.1, nil])
    }

    @Test func headerCountsAllProcessesIncludingUnreadable() {
        let snapshot = ProcessSnapshot(processes: [ProcessUsage(pid: 1, name: "a", path: "", cpuCores: 0, memory: 0, threads: 1)],
                                       apps: [], unreadableCount: 9)
        #expect(snapshot.totalProcessCount == 10)
    }
}
