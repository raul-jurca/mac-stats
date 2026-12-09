import Foundation
import Testing
@testable import MonitorCore

@Suite struct BatteryStatusTests {
    @Test func parsesPowerSourceDescription() throws {
        let description: [String: Any] = [
            "Type": "InternalBattery", "Current Capacity": 80, "Max Capacity": 100,
            "Is Charging": true, "Power Source State": "AC Power", "Time to Empty": -1, "Time to Full Charge": 45,
        ]
        let status = try #require(BatteryStatus(powerSource: description))
        #expect(status.fraction == 0.8)
        #expect(status.isCharging)
        #expect(status.onExternalPower)
        #expect(status.minutesRemaining == nil)
        #expect(status.minutesToFull == 45)
    }

    @Test func onBatteryReportsTimeRemaining() throws {
        let description: [String: Any] = [
            "Type": "InternalBattery", "Current Capacity": 50, "Max Capacity": 100,
            "Is Charging": false, "Power Source State": "Battery Power", "Time to Empty": 120,
        ]
        let status = try #require(BatteryStatus(powerSource: description))
        #expect(!status.onExternalPower)
        #expect(status.minutesRemaining == 120)
    }

    @Test func nonBatterySourceOrMissingCapacityIsNil() {
        #expect(BatteryStatus(powerSource: ["Type": "UPS", "Current Capacity": 10, "Max Capacity": 100]) == nil)
        #expect(BatteryStatus(powerSource: ["Type": "InternalBattery"]) == nil)
    }
}

@Suite struct StorageUsageTests {
    @Test func fractionIsUsedOverTotal() {
        let usage = StorageUsage(total: 1000, available: 250)
        #expect(usage.used == 750)
        #expect(usage.fraction == 0.75)
    }

    @Test func availableAboveTotalClampsToZeroUsed() {
        // "available for important usage" counts purgeable space and can exceed what is free.
        #expect(StorageUsage(total: 100, available: 150).used == 0)
    }

    @Test func liveStartupVolumeIsReadable() throws {
        let usage = try #require(StorageSampler().sample())
        #expect(usage.total > 0)
    }
}
