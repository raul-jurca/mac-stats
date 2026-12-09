import Foundation
import Synchronization
import Testing
@testable import MonitorCore

@Suite struct SchedulerTests {
    final class Log: Sendable {
        let readings = Mutex<[String]>([])
        func append(_ reading: Reading) {
            let name = switch reading {
            case .fast: "fast"
            case .slow: "slow"
            case .sensors: "sensors"
            case .processes: "processes"
            }
            readings.withLock { $0.append(name) }
        }
        var names: [String] { readings.withLock { $0 } }
    }

    func fakeReaders() -> TierReaders {
        TierReaders(
            fast: { _ in FastReading(cpu: nil, memory: nil, network: nil) },
            slow: { _ in SlowReading(battery: nil, storage: nil, gpu: nil) },
            sensors: { nil },
            processes: { ProcessSnapshot(processes: [], apps: [], unreadableCount: 0) })
    }

    @Test func runsOnlyTheTiersThePlanAsksFor() async throws {
        let log = Log()
        let scheduler = Scheduler(readers: fakeReaders(), timeScale: 0.02) { log.append($0) }
        scheduler.update(Demand(menuBar: [.cpu], window: .closed, windowBar: [], pauseWhenHidden: true), fastInterval: .one)
        try await Task.sleep(for: .milliseconds(120))
        scheduler.stop()
        let names = log.names
        #expect(names.contains("fast"))
        #expect(!names.contains("processes"))
        #expect(!names.contains("sensors"))
        #expect(!names.contains("slow"))
    }

    @Test func readsImmediatelyWhenATierStarts() async throws {
        let log = Log()
        let scheduler = Scheduler(readers: fakeReaders(), timeScale: 1) { log.append($0) }
        scheduler.update(Demand(menuBar: [.battery], window: .closed, windowBar: [], pauseWhenHidden: true), fastInterval: .five)
        try await Task.sleep(for: .milliseconds(100))
        scheduler.stop()
        #expect(log.names == ["slow"])
    }

    @Test func emptyDemandStopsAllTimers() async throws {
        let log = Log()
        let scheduler = Scheduler(readers: fakeReaders(), timeScale: 0.02) { log.append($0) }
        scheduler.update(Demand(menuBar: [.cpu], window: .closed, windowBar: [], pauseWhenHidden: true), fastInterval: .one)
        try await Task.sleep(for: .milliseconds(60))
        scheduler.update(Demand(menuBar: [], window: .closed, windowBar: [], pauseWhenHidden: true), fastInterval: .one)
        try await Task.sleep(for: .milliseconds(30))
        let countAfterStop = log.names.count
        try await Task.sleep(for: .milliseconds(100))
        #expect(log.names.count == countAfterStop)
    }
}
