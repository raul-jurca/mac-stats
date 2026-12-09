import Foundation

/// Temperatures and fans from the SMC (UNDOCUMENTED, may break between macOS releases).
/// The key list is enumerated once on first use; later samples read only the keys that
/// returned a plausible temperature, capped per category, which keeps each tick to ~30 calls.
public final class SMCSensorSampler: Sampler {
    private var connection: SMCConnection?
    private var temperatureKeys: [(key: String, category: TemperatureCategory)]?
    private var fanCount: Int?
    private var fanLimits: [Int: (min: Double?, max: Double?)] = [:]
    private var connectAttempts = 0
    private let perCategory: Int

    /// `perCategory` caps how many sensors of each category are read per tick (see `SensorSelection`).
    public init(perCategory: Int = 8) {
        self.perCategory = perCategory
    }

    public func sample() -> SensorReadings? {
        // A failed connection or an empty discovery is retried a few times (sensors can be
        // unavailable right after wake), then given up on so a Mac without them costs nothing.
        if connection == nil, connectAttempts < 3 {
            connectAttempts += 1
            connection = SMCConnection()
        }
        guard let smc = connection else { return nil }
        let keys = temperatureKeys ?? SensorSelection.pick(discoverTemperatureKeys(smc), perCategory: perCategory)
        if !keys.isEmpty || connectAttempts >= 3 { temperatureKeys = keys } else { connectAttempts += 1 }
        let temperatures = keys.compactMap { entry -> TemperatureReading? in
            guard let celsius = smc.value(entry.key), TemperatureReading.isPlausible(celsius) else { return nil }
            return TemperatureReading(key: entry.key, category: entry.category, celsius: celsius)
        }
        let fans = readFans(smc)
        guard !temperatures.isEmpty || !fans.isEmpty else { return nil }
        return SensorReadings(temperatures: temperatures, fans: fans)
    }

    private func discoverTemperatureKeys(_ smc: SMCConnection) -> [(key: String, category: TemperatureCategory)] {
        guard let count = smc.keyCount, count > 0, count < 10_000 else { return [] }
        return (0..<count).compactMap { index in
            guard let key = smc.key(at: index), let category = TemperatureCategory(smcKey: key),
                  let celsius = smc.value(key), TemperatureReading.isPlausible(celsius) else { return nil }
            return (key, category)
        }
    }

    private func readFans(_ smc: SMCConnection) -> [FanReading] {
        if fanCount == nil { fanCount = smc.value("FNum").map(Int.init) ?? 0 }
        return (0..<(fanCount ?? 0)).compactMap { index in
            guard let rpm = smc.value("F\(index)Ac") else { return nil }
            // Minimum and maximum speeds are fixed: read once.
            let limits = fanLimits[index] ?? (smc.value("F\(index)Mn"), smc.value("F\(index)Mx"))
            fanLimits[index] = limits
            return FanReading(index: index, rpm: max(rpm, 0), minRPM: limits.min, maxRPM: limits.max)
        }
    }
}
