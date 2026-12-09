import Foundation
import IOKit
import IOKit.ps

/// Internal battery, from IOKit power sources (public). Nil on Macs without a battery.
/// Cycle count comes from the `AppleSmartBattery` registry entry (public IOKit registry read).
public final class BatterySampler: Sampler {
    public init() {}

    public func sample() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  var status = BatteryStatus(powerSource: description) else { continue }
            status.cycleCount = Self.cycleCount()
            return status
        }
        return nil
    }

    static func cycleCount() -> Int? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, "CycleCount" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Int
    }
}
