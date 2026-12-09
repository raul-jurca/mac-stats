import MonitorCore
import SwiftUI

extension Metric {
    /// Full, translated name (Romanian in Localizable.xcstrings).
    var title: LocalizedStringResource {
        switch self {
        case .cpu: "Processor"
        case .memory: "Memory"
        case .gpu: "Graphics"
        case .temperature: "Temperature"
        case .battery: "Battery"
        case .network: "Network"
        case .storage: "Storage"
        case .fans: "Fans"
        }
    }
}
