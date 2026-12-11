/// Names of the icons in MonitorIcons/Assets.xcassets (template images, tinted by their context).
public enum Glyph: String, CaseIterable, Sendable {
    case apps = "glyph-apps"
    case customize = "glyph-customize"
    case energy = "glyph-energy"
    case forceQuit = "glyph-force-quit"
    case showInFinder = "glyph-show-in-finder"
    case interval = "glyph-interval"
    case pause = "glyph-pause"
    case widgets = "glyph-widgets"
    case menuBar = "menu-bar-icon"
}

extension Metric {
    /// The metric's icon in the asset catalog.
    public var glyph: String {
        switch self {
        case .cpu: "glyph-processor"
        case .memory: "glyph-memory"
        case .gpu: "glyph-graphics"
        case .temperature: "glyph-temperature"
        case .battery: "glyph-battery"
        case .network: "glyph-network"
        case .storage: "glyph-storage"
        case .fans: "glyph-fans"
        }
    }
}

extension AppDetail.MeterKind {
    /// The detail card's icon: disk activity uses the storage glyph.
    public var glyph: String {
        switch self {
        case .processor: Metric.cpu.glyph
        case .memory: Metric.memory.glyph
        case .energy: Glyph.energy.rawValue
        case .disk: Metric.storage.glyph
        }
    }
}
