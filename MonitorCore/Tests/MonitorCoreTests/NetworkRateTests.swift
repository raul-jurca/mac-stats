import Testing
@testable import MonitorCore

@Suite struct NetworkRateTests {
    @Test func rateIsSummedDeltaOverElapsedSeconds() {
        let before = ["en0": InterfaceCounters(bytesIn: 1000, bytesOut: 500), "en1": InterfaceCounters(bytesIn: 0, bytesOut: 0)]
        let after = ["en0": InterfaceCounters(bytesIn: 3000, bytesOut: 1500), "en1": InterfaceCounters(bytesIn: 2000, bytesOut: 0)]
        let rate = NetworkRate(from: before, to: after, seconds: 2)
        #expect(rate.bytesInPerSecond == 2000)
        #expect(rate.bytesOutPerSecond == 500)
    }

    @Test func interfaceWithoutBaselineIsIgnored() {
        let after = ["utun3": InterfaceCounters(bytesIn: 9_000_000, bytesOut: 9_000_000)]
        let rate = NetworkRate(from: [:], to: after, seconds: 1)
        #expect(rate.bytesInPerSecond == 0)
    }

    @Test func counterResetCountsAsZeroForThatInterface() {
        let before = ["en0": InterfaceCounters(bytesIn: 5000, bytesOut: 5000)]
        let after = ["en0": InterfaceCounters(bytesIn: 100, bytesOut: 6000)]
        let rate = NetworkRate(from: before, to: after, seconds: 1)
        #expect(rate.bytesInPerSecond == 0)
        #expect(rate.bytesOutPerSecond == 1000)
    }

    @Test func nonPositiveIntervalGivesZero() {
        let c = ["en0": InterfaceCounters(bytesIn: 1, bytesOut: 1)]
        #expect(NetworkRate(from: c, to: c, seconds: 0).bytesInPerSecond == 0)
    }
}
