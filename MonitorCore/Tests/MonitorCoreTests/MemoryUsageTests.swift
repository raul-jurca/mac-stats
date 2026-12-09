import Testing
@testable import MonitorCore

@Suite struct MemoryUsageTests {
    // Activity Monitor: Memory Used = App Memory + Wired + Compressed,
    // App Memory = internal - purgeable, Cached Files = external + purgeable.
    let pages = VMPageCounts(
        pageSize: 16384, internalPages: 1000, purgeable: 100, external: 300,
        wired: 200, compressor: 50, free: 400
    )

    @Test func usedFollowsActivityMonitorFormula() {
        let usage = MemoryUsage(pages: pages, totalBytes: 16384 * 4000)
        #expect(usage.app == 900 * 16384)
        #expect(usage.wired == 200 * 16384)
        #expect(usage.compressed == 50 * 16384)
        #expect(usage.used == 1150 * 16384)
        #expect(usage.cached == 400 * 16384)
    }

    @Test func fractionIsUsedOverTotal() {
        let usage = MemoryUsage(pages: pages, totalBytes: 16384 * 2300)
        #expect(usage.fraction == 0.5)
    }

    @Test func purgeableLargerThanInternalDoesNotUnderflow() {
        let odd = VMPageCounts(pageSize: 4096, internalPages: 10, purgeable: 20, external: 0, wired: 0, compressor: 0, free: 0)
        #expect(MemoryUsage(pages: odd, totalBytes: 4096 * 100).app == 0)
    }
}
