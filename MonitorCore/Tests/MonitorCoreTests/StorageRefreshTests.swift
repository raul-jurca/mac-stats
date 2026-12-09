import Foundation
import Testing
@testable import MonitorCore

/// Runs off the main thread with no run loop, like the scheduler's queue.
@Suite(.serialized) struct StorageRefreshTests {
    func withScratchFile(megabytes: Int, _ body: () throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("storage-refresh-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: url) }
        let chunk = Data(repeating: 0xA5, count: 1 << 20)
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let handle = try FileHandle(forWritingTo: url)
        for _ in 0..<megabytes { handle.write(chunk) }
        try handle.synchronize()
        try handle.close()
        try body()
    }

    @Test func reusedSamplerSeesFreeSpaceChange() throws {
        let sampler = StorageSampler(refreshInterval: .zero)
        let before = try #require(sampler.sample())
        try withScratchFile(megabytes: 512) {
            let after = try #require(sampler.sample())
            #expect(before.available - after.available > 256 << 20,
                    "available went from \(before.available) to \(after.available)")
        }
    }

    @Test func withinRefreshIntervalTheLastValueIsReused() throws {
        let sampler = StorageSampler(refreshInterval: .seconds(3600))
        let before = try #require(sampler.sample())
        try withScratchFile(megabytes: 512) {
            #expect(sampler.sample() == before)
        }
    }
}
