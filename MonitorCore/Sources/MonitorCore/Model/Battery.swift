/// Internal battery state. Battery temperature is not part of it: the power-sources
/// interface no longer exposes it on macOS 27 (see the plan, section 4).
public struct BatteryStatus: Equatable, Sendable {
    public var fraction: Double
    public var isCharging: Bool
    public var onExternalPower: Bool
    public var minutesRemaining: Int?
    public var minutesToFull: Int?
    public var cycleCount: Int?

    /// Parses one entry of `IOPSCopyPowerSourcesList`. Keys are the string values of the
    /// `kIOPS…Key` constants. Returns nil for anything that is not the internal battery.
    public init?(powerSource d: [String: Any]) {
        guard d["Type"] as? String == "InternalBattery",
              let current = d["Current Capacity"] as? Int,
              let max = d["Max Capacity"] as? Int, max > 0 else { return nil }
        fraction = Double(current) / Double(max)
        isCharging = d["Is Charging"] as? Bool ?? false
        onExternalPower = d["Power Source State"] as? String == "AC Power"
        minutesRemaining = (d["Time to Empty"] as? Int).flatMap { $0 > 0 ? $0 : nil }
        minutesToFull = (d["Time to Full Charge"] as? Int).flatMap { $0 > 0 ? $0 : nil }
        cycleCount = nil
    }
}
