import Foundation

/// The user's choices. Persisted as JSON in UserDefaults by `PreferencesStore`.
public struct Preferences: Equatable, Sendable {
    public var menuBar: Set<Metric>
    public var windowBar: Set<Metric>
    public var fastInterval: FastInterval
    public var pauseWhenHidden: Bool
    public var appSort: AppSort

    /// 5 s keeps the menu bar well inside its budget: each change of the status item's text
    /// costs AppKit a redraw, and at 2 s that alone put the app at the 0.5% line
    /// (docs/performance.md). 1 s and 2 s stay available in Settings.
    public static let defaultFastInterval: FastInterval = .five

    public init(menuBar: Set<Metric> = Metric.defaultMenuBar, windowBar: Set<Metric> = Metric.defaultWindowBar,
                fastInterval: FastInterval = Preferences.defaultFastInterval, pauseWhenHidden: Bool = true,
                appSort: AppSort = AppSort()) {
        self.menuBar = menuBar.intersection(Metric.menuBarChoices)
        self.windowBar = windowBar
        self.fastInterval = fastInterval
        self.pauseWhenHidden = pauseWhenHidden
        self.appSort = appSort
    }

    public var orderedMenuBar: [Metric] { Metric.menuBarOrder.filter(menuBar.contains) }
    public var orderedWindowBar: [Metric] { Metric.allCases.filter(windowBar.contains) }

    public mutating func toggleMenuBar(_ metric: Metric) {
        guard Metric.menuBarChoices.contains(metric) else { return }
        if menuBar.contains(metric) { menuBar.remove(metric) } else { menuBar.insert(metric) }
    }

    public mutating func toggleWindowBar(_ metric: Metric) {
        if windowBar.contains(metric) { windowBar.remove(metric) } else { windowBar.insert(metric) }
    }

    public mutating func restoreMenuBarDefaults() { menuBar = Metric.defaultMenuBar }
}

extension Preferences: Codable {
    private enum CodingKeys: String, CodingKey { case menuBar, windowBar, fastInterval, pauseWhenHidden, appSort }

    /// Tolerant decoding: unknown metric names (from a newer version) are dropped and missing
    /// keys take their default, so a settings file never resets everything.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func metrics(_ key: CodingKeys, _ fallback: Set<Metric>) -> Set<Metric> {
            guard let names = try? c.decode([String].self, forKey: key) else { return fallback }
            return Set(names.compactMap(Metric.init(rawValue:)))
        }
        self.init(menuBar: metrics(.menuBar, Metric.defaultMenuBar),
                  windowBar: metrics(.windowBar, Metric.defaultWindowBar),
                  fastInterval: (try? c.decode(FastInterval.self, forKey: .fastInterval)) ?? Preferences.defaultFastInterval,
                  pauseWhenHidden: (try? c.decode(Bool.self, forKey: .pauseWhenHidden)) ?? true,
                  appSort: (try? c.decode(AppSort.self, forKey: .appSort)) ?? AppSort())
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Metric.allCases.filter(menuBar.contains).map(\.rawValue), forKey: .menuBar)
        try c.encode(Metric.allCases.filter(windowBar.contains).map(\.rawValue), forKey: .windowBar)
        try c.encode(fastInterval, forKey: .fastInterval)
        try c.encode(pauseWhenHidden, forKey: .pauseWhenHidden)
        try c.encode(appSort, forKey: .appSort)
    }
}

public struct PreferencesStore: @unchecked Sendable {
    public static let key = "preferences.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> Preferences {
        guard let data = defaults.data(forKey: Self.key),
              let prefs = try? JSONDecoder().decode(Preferences.self, from: data) else { return Preferences() }
        return prefs
    }

    public func save(_ prefs: Preferences) {
        if let data = try? JSONEncoder().encode(prefs) { defaults.set(data, forKey: Self.key) }
    }
}

extension Demand {
    public init(preferences: Preferences, window: WindowState) {
        self.init(menuBar: preferences.menuBar, window: window, windowBar: preferences.windowBar,
                  pauseWhenHidden: preferences.pauseWhenHidden)
    }
}
