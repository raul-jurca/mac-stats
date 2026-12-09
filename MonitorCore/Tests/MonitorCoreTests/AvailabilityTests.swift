import Testing
@testable import MonitorCore

@MainActor @Suite struct AvailabilityTests {
    @Test func requestedButMissingValueIsUnavailable() {
        let store = Store()
        store.apply(.slow(SlowReading(battery: nil, storage: StorageUsage(total: 1, available: 0), gpu: nil,
                                      requested: [.battery, .storage])))
        #expect(store.values.availability(.battery) == .unavailable)
        #expect(store.values.availability(.storage) == .available)
        #expect(store.values.availability(.gpu) == .waiting) // never requested
    }

    @Test func valueArrivingLaterClearsUnavailable() {
        let store = Store()
        store.apply(.slow(SlowReading(battery: nil, storage: nil, gpu: nil, requested: [.gpu])))
        store.apply(.slow(SlowReading(battery: nil, storage: nil, gpu: GPUUsage(fraction: 0.1), requested: [.gpu])))
        #expect(store.values.availability(.gpu) == .available)
    }

    @Test func noSensorsMeansTemperatureAndFansUnavailable() {
        let store = Store()
        store.apply(.sensors(nil))
        #expect(store.values.availability(.temperature) == .unavailable)
        #expect(store.values.availability(.fans) == .unavailable)
    }

    @Test func fanlessMacHasTemperatureButNoFans() {
        let store = Store()
        store.apply(.sensors(SensorReadings(temperatures: [TemperatureReading(key: "Tg01", category: .gpu, celsius: 40)], fans: [])))
        #expect(store.values.availability(.temperature) == .available)
        #expect(store.values.availability(.fans) == .unavailable)
    }
}
