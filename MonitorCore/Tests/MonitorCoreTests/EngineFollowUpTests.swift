import Foundation
import Testing
@testable import MonitorCore

@Suite struct EngineFollowUpTests {
    @Test func firstFastReadAlreadyHasProcessorAndNetwork() {
        let reading = TierReaders.live().fast([.cpu, .network])
        #expect(reading.cpu != nil)
        #expect(reading.network != nil)
    }

    @Test func pidReusedByANewProcessWithTheSameNameStartsFromZero() {
        func sample(start: UInt64, cpuNs: UInt64) -> ProcessSample {
            ProcessSample(pid: 7, name: "worker", path: "/usr/bin/worker", cpuTimeNs: cpuNs, footprint: 1, threads: 1,
                          diskBytesRead: 0, diskBytesWritten: 0, energyNJ: 0, startTime: start)
        }
        let old = sample(start: 100, cpuNs: 1_000_000_000)
        let reused = sample(start: 200, cpuNs: 3_000_000_000)
        #expect(ProcessUsage(from: old, to: reused, seconds: 1).cpuCores == 0)
        let same = sample(start: 100, cpuNs: 3_000_000_000)
        #expect(ProcessUsage(from: old, to: same, seconds: 1).cpuCores == 2)
    }

    @Test func ownUsageReportsThisProcess() throws {
        let sampler = OwnUsageSampler()
        _ = sampler.sample()
        let deadline = Date().addingTimeInterval(0.2)
        var spin = 0.0
        while Date() < deadline { spin += sin(spin) }
        let usage = try #require(sampler.sample())
        #expect(usage.memory > 0)
        #expect(usage.cpuCores > 0.2, "spin \(spin)")
    }
}
