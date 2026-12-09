import Foundation

/// Value formatting shared by the app, the menu bar and the widgets.
public enum Format {
    /// `fraction` is 0...1; out-of-range values are clamped.
    public static func percent(_ fraction: Double) -> String {
        let clamped = min(max(fraction, 0), 1)
        return "\(Int((clamped * 100).rounded(.toNearestOrAwayFromZero)))%"
    }

    private static let units = ["B", "KB", "MB", "GB", "TB", "PB"]

    public static func bytes(_ value: UInt64) -> String {
        if value < 1024 { return "\(value) B" }
        var amount = Double(value)
        var unit = 0
        while amount >= 1024, unit < units.count - 1 {
            amount /= 1024
            unit += 1
        }
        return String(format: "%.1f %@", amount, units[unit])
    }

    public static func rate(bytesPerSecond: Double) -> String {
        bytes(UInt64(max(bytesPerSecond, 0))) + "/s"
    }

    public static func celsius(_ value: Double) -> String {
        "\(Int(value.rounded())) °C"
    }

    /// Locale-aware number with a fixed number of decimals, rounding halves away from zero.
    public static func decimal(_ value: Double, digits: Int, locale: Locale = .autoupdatingCurrent) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).rounded(rule: .toNearestOrAwayFromZero).locale(locale))
    }

    static let gibibyte = 1_073_741_824.0
    static let mebibyte = 1_048_576.0
}
