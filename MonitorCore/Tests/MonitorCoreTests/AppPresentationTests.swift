import Foundation
import Testing
@testable import MonitorCore

@Suite struct AppPresentationTests {
    let en = Locale(identifier: "en_US")
    let context = AppContext(coreCount: 10, totalMemory: 16 << 30)

    func app(_ name: String, cpuCores: Double, memoryGB: Double, watts: Double = 0, pids: [Int32] = [42],
             threads: Int = 10, impact: Double, bundle: String? = nil, read: Double = 0, write: Double = 0) -> AppUsage {
        AppUsage(id: bundle ?? "/usr/bin/\(name)", name: name, bundlePath: bundle, pids: pids, cpuCores: cpuCores,
                 memory: UInt64(memoryGB * Double(1 << 30)), threads: threads, diskReadPerSecond: read,
                 diskWritePerSecond: write, watts: watts, impact: impact)
    }

    @Test func rowShowsShareOfTotalCapacityAndImpactRelativeToTheTopApp() {
        let apps = [app("Google Chrome", cpuCores: 1.84, memoryGB: 2.9, pids: [4312, 4400], threads: 86, impact: 0.4),
                    app("Mail", cpuCores: 0.08, memoryGB: 0.4, impact: 0.1)]
        let rows = AppRow.rows(apps, context: context, locale: en)
        #expect(rows[0].initials == "GC")
        #expect(rows[0].cpuText == "18.4%")
        #expect(rows[0].pid == 4312)
        #expect(rows[0].threads == 86)
        #expect(rows[0].impactFraction == 1)
        #expect(rows[1].initials == "MA")
        #expect(rows[1].impactFraction == 0.25)
    }

    @Test func mainPidIsTheLowestPidOfTheApp() {
        let a = app("X", cpuCores: 0, memoryGB: 0, pids: [900, 300], impact: 0)
        #expect(a.mainPid == 300)
    }

    @Test func detailMetersUseShareOfMachineAndOfAllApps() {
        let apps = [app("Xcode", cpuCores: 1.21, memoryGB: 3.4, watts: 3, impact: 0.3, read: 1_048_576, write: 1_048_576),
                    app("Other", cpuCores: 0.1, memoryGB: 1, watts: 9, impact: 0.1, read: 2_097_152)]
        let detail = AppDetail(app: apps[0], allApps: apps, context: context, locale: en)
        #expect(detail.meters.map(\.metric) == [.processor, .memory, .energy, .disk])
        #expect(detail.meters[0].valueText == "12.1%")
        #expect(detail.meters[0].fraction == 0.121)
        #expect(detail.meters[1].valueText == "3.4 GB")
        #expect(detail.meters[1].caption == .ofTotalMemory("16 GB"))
        #expect(detail.meters[2].valueText == "3.0 W")
        #expect(detail.meters[2].fraction == 0.25)
        #expect(detail.meters[3].valueText == "2.0 MB/s")
        #expect(detail.meters[3].fraction == 0.5)
    }

    @Test func highUsageWhenAboveAQuarterOfProcessorOrEnergy() {
        let heavy = app("Heavy", cpuCores: 3, memoryGB: 1, impact: 0.3)
        let light = app("Light", cpuCores: 0.1, memoryGB: 1, watts: 1, impact: 0.01)
        let other = app("Other", cpuCores: 0, memoryGB: 0, watts: 2, impact: 0)
        #expect(AppDetail(app: heavy, allApps: [heavy, light], context: context, locale: en).isHighUsage)
        #expect(!AppDetail(app: light, allApps: [heavy, light, other, other, other], context: context, locale: en).isHighUsage)
    }

    @Test func historyIsConvertedToShareOfMachine() {
        var history = RingBuffer<Double>(capacity: 3)
        history.append(5)
        history.append(10)
        #expect(AppDetail.historyShares(history, coreCount: 10) == [0.5, 1])
    }
}
