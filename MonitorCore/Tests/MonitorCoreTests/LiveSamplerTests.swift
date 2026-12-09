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

@Suite struct LiveProcessSamplerTests {
    @Test func seesOwnProcessWithMemoryAndCPU() throws {
        let sampler = ProcessSampler()
        _ = sampler.sample()
        let deadline = Date().addingTimeInterval(0.3)
        var spin = 0.0
        while Date() < deadline { spin += sin(spin) } // burn CPU so the delta is visible
        let snapshot = try #require(sampler.sample())
        let me = try #require(snapshot.processes.first { $0.pid == getpid() })
        #expect(me.memory > 0)
        #expect(me.threads > 0)
        #expect(me.cpuCores > 0.3, "spun ~0.3 s, got \(me.cpuCores) cores, spin \(spin)")
        #expect(!snapshot.apps.isEmpty)
    }
}

/// Undocumented sources: they may be missing on some Macs, so absence is allowed,
/// but whatever is returned must be plausible.
@Suite struct LiveUndocumentedSamplerTests {
    @Test func smcReadingsArePlausibleWhenPresent() {
        guard let readings = SMCSensorSampler().sample() else { return }
        for reading in readings.temperatures {
            #expect(TemperatureReading.isPlausible(reading.celsius), "\(reading.key) = \(reading.celsius)")
        }
        for fan in readings.fans {
            #expect(fan.rpm >= 0 && fan.rpm < 10_000)
        }
    }

    @Test func gpuUtilizationIsAFractionWhenPresent() {
        guard let usage = GPUSampler().sample() else { return }
        #expect((0...1).contains(usage.fraction))
    }
}

/// After a pause, the first reading must not average over the whole paused period.
@Suite struct SamplerResetTests {
    @Test func cpuNeedsAFreshBaselineAfterReset() {
        let sampler = CPUSampler()
        _ = sampler.sample()
        sampler.reset()
        #expect(sampler.sample() == nil)
    }

    @Test func networkNeedsAFreshBaselineAfterReset() {
        let sampler = NetworkSampler()
        _ = sampler.sample()
        sampler.reset()
        #expect(sampler.sample() == nil)
    }

    @Test func processRatesAreZeroAfterReset() throws {
        let sampler = ProcessSampler()
        _ = sampler.sample()
        let deadline = Date().addingTimeInterval(0.2)
        var spin = 0.0
        while Date() < deadline { spin += sin(spin) }
        sampler.reset()
        let me = try #require(sampler.sample()?.processes.first { $0.pid == getpid() })
        #expect(me.cpuCores == 0, "spin \(spin)")
    }
}

@Suite struct NetworkInterfaceNameTests {
    /// Interface names from the routing message must match what getifaddrs reports.
    @Test func namesMatchGetifaddrsLinkInterfaces() throws {
        var expected = Set<String>()
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return }
        defer { freeifaddrs(list) }
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = entry.pointee
            guard ifa.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), (ifa.ifa_flags & UInt32(IFF_LOOPBACK)) == 0 else { continue }
            expected.insert(String(cString: ifa.ifa_name))
        }
        let counters = try #require(NetworkSampler.readCounters())
        #expect(Set(counters.keys) == expected)
    }
}
