import Foundation
import Testing
@testable import MonitorCore

/// Read the real system. They check plausibility, not exact values.
@Suite struct LiveSamplerTests {
    @Test func cpuSamplerNeedsTwoReadingsThenReportsEveryCore() throws {
        let sampler = CPUSampler()
        #expect(sampler.sample() == nil)
        Thread.sleep(forTimeInterval: 0.2)
        let usage = try #require(sampler.sample())
        #expect(usage.cores.count == ProcessInfo.processInfo.processorCount)
        #expect((0...1).contains(usage.total.total))
    }

    @Test func memorySamplerTotalMatchesPhysicalMemory() throws {
        let usage = try #require(MemorySampler().sample())
        #expect(usage.total == ProcessInfo.processInfo.physicalMemory)
        #expect(usage.used > 0 && usage.used <= usage.total)
    }

    @Test func networkCountersExcludeLoopback() throws {
        let counters = try #require(NetworkSampler.readCounters())
        #expect(counters["lo0"] == nil)
        #expect(!counters.isEmpty)
    }

    @Test func networkSamplerNeedsTwoReadings() throws {
        let sampler = NetworkSampler()
        #expect(sampler.sample() == nil)
        Thread.sleep(forTimeInterval: 0.1)
        let rate = try #require(sampler.sample())
        #expect(rate.bytesInPerSecond >= 0)
    }
}
