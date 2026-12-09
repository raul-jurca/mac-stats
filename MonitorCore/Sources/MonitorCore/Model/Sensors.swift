public enum TemperatureCategory: String, Sendable, CaseIterable {
    case cpu, gpu, battery, storage, other

    /// Classifies Apple Silicon SMC temperature keys. Key meanings are undocumented and
    /// inferred from community research; nil for keys that are not temperatures.
    public init?(smcKey key: String) {
        guard key.count == 4, key.first == "T" else { return nil }
        let prefix = key.prefix(2)
        switch prefix {
        case "Tp", "Te": self = .cpu
        case "Tg": self = .gpu
        case "TB": self = .battery
        case "TH": self = .storage
        default: self = .other
        }
    }
}

public struct TemperatureReading: Equatable, Sendable {
    public var key: String
    public var category: TemperatureCategory
    public var celsius: Double

    public init(key: String, category: TemperatureCategory, celsius: Double) {
        self.key = key
        self.category = category
        self.celsius = celsius
    }

    /// Unused slots report 0 and some M4 keys (Tp01…) report 2–5, which are not temperatures; real die and battery sensors sit well inside this range.
    public static func isPlausible(_ celsius: Double) -> Bool { celsius >= 10 && celsius < 130 }
}

public struct FanReading: Equatable, Sendable {
    public var index: Int
    public var rpm: Double
    public var minRPM: Double?
    public var maxRPM: Double?

    public init(index: Int, rpm: Double, minRPM: Double?, maxRPM: Double?) {
        self.index = index
        self.rpm = rpm
        self.minRPM = minRPM
        self.maxRPM = maxRPM
    }
}

public struct SensorReadings: Equatable, Sendable {
    public var temperatures: [TemperatureReading]
    public var fans: [FanReading]

    public init(temperatures: [TemperatureReading], fans: [FanReading]) {
        self.temperatures = temperatures
        self.fans = fans
    }

    public func average(_ category: TemperatureCategory) -> Double? {
        let values = temperatures.filter { $0.category == category }.map(\.celsius)
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

public struct GPUUsage: Equatable, Sendable {
    public var fraction: Double

    public init(fraction: Double) { self.fraction = fraction }

    /// Parses the IOAccelerator `PerformanceStatistics` dictionary (undocumented).
    public init?(performanceStatistics stats: [String: Any]) {
        guard let percent = stats["Device Utilization %"] as? Int else { return nil }
        fraction = Double(min(max(percent, 0), 100)) / 100
    }
}

public enum SMCKey {
    public static func code(_ key: String) -> UInt32 {
        key.utf8.prefix(4).reduce(0) { $0 << 8 | UInt32($1) }
    }

    public static func string(_ code: UInt32) -> String {
        let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}

public enum SMCValue {
    /// Decodes the raw bytes of an SMC value. Integer and fixed-point types are big-endian;
    /// `flt ` is a little-endian Float32 on Apple Silicon.
    public static func decode(type: String, bytes: [UInt8]) -> Double? {
        func bigEndian(_ count: Int) -> UInt32? {
            guard bytes.count >= count else { return nil }
            return bytes.prefix(count).reduce(0) { $0 << 8 | UInt32($1) }
        }
        switch type {
        case "flt ":
            guard bytes.count >= 4 else { return nil }
            let bits = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
            return Double(Float32(bitPattern: bits))
        case "sp78":
            return bigEndian(2).map { Double(Int16(bitPattern: UInt16($0))) / 256 }
        case "fpe2":
            return bigEndian(2).map { Double($0) / 4 }
        case "ui8 ": return bigEndian(1).map(Double.init)
        case "ui16": return bigEndian(2).map(Double.init)
        case "ui32": return bigEndian(4).map(Double.init)
        default: return nil
        }
    }
}

public enum SensorSelection {
    /// Keys to read on every tick: no `.other` sensors (the interface never shows them) and at
    /// most `perCategory` per category, spread evenly across the discovered keys so the average
    /// still covers the whole die. Reading every sensor costs ~50 ms per tick on an M4 Pro.
    public static func pick(_ keys: [(key: String, category: TemperatureCategory)],
                            perCategory: Int) -> [(key: String, category: TemperatureCategory)] {
        TemperatureCategory.allCases.filter { $0 != .other }.flatMap { category in
            let group = keys.filter { $0.category == category }
            guard group.count > perCategory, perCategory > 1 else { return Array(group.prefix(max(perCategory, 0))) }
            return (0..<perCategory).map { group[Int((Double($0) * Double(group.count - 1) / Double(perCategory - 1)).rounded())] }
        }
    }
}
