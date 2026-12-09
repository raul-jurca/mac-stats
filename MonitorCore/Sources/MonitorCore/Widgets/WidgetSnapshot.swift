import Foundation

/// What the desktop widgets show: a small snapshot the app writes to the shared App Group
/// container. Widgets are not real time (WidgetKit allows a few dozen reloads a day), so the
/// snapshot carries its date and the widgets always show it.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct TopApp: Codable, Equatable, Sendable {
        public var name: String
        /// Processor as a share of the whole machine.
        public var cpuShare: Double

        public init(name: String, cpuShare: Double) {
            self.name = name
            self.cpuShare = cpuShare
        }
    }

    public var date: Date
    public var fractions: [Metric: Double]
    public var memoryUsed: UInt64?
    public var memoryTotal: UInt64?
    public var temperature: Double?
    public var topApps: [TopApp]

    public static let topAppCount = 7

    public init(date: Date, fractions: [Metric: Double], memoryUsed: UInt64?, memoryTotal: UInt64?,
                temperature: Double?, topApps: [TopApp]) {
        self.date = date
        self.fractions = fractions
        self.memoryUsed = memoryUsed
        self.memoryTotal = memoryTotal
        self.temperature = temperature
        self.topApps = topApps
    }

    public init(values: MetricValues, apps: [AppUsage], context: AppContext, date: Date = .now) {
        var fractions: [Metric: Double] = [:]
        for metric in Metric.allCases { fractions[metric] = values.fraction(metric) }
        let top = apps.sorted { $0.cpuCores > $1.cpuCores }.prefix(Self.topAppCount).map {
            TopApp(name: $0.name, cpuShare: AppRow.share($0.cpuCores, context))
        }
        self.init(date: date, fractions: fractions, memoryUsed: values.memory?.used, memoryTotal: values.memory?.total,
                  temperature: values.temperature, topApps: Array(top))
    }

    /// Sample values for the widget gallery and WidgetKit's redacted placeholder only, never
    /// shown as data.
    public static let placeholder = WidgetSnapshot(
        date: .now, fractions: [.cpu: 0.37, .memory: 0.70, .gpu: 0.22, .battery: 0.82], memoryUsed: 11 << 30,
        memoryTotal: 16 << 30, temperature: 58,
        topApps: [TopApp(name: "Safari", cpuShare: 0.18), TopApp(name: "Xcode", cpuShare: 0.12), TopApp(name: "Mail", cpuShare: 0.01)])
}

/// Limits widget reloads to one per `minimumInterval`.
public struct WidgetRefreshPolicy: Sendable {
    public var minimumInterval: TimeInterval

    public init(minimumInterval: TimeInterval = 1800) {
        self.minimumInterval = minimumInterval
    }

    public func shouldRefresh(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= minimumInterval
    }

    public var reloadsPerDay: Int { Int(86_400 / minimumInterval) }
}

/// Reads and writes the snapshot file in the shared container.
public struct WidgetSnapshotStore: Sendable {
    public static let appGroupSuffix = "com.example.macstats.shared"
    public static let fileName = "widget-snapshot.json"
    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// The App Group container, when the process has the entitlement (app and widget extension).
    public static func shared(teamPrefix: String?) -> WidgetSnapshotStore? {
        guard let teamPrefix, !teamPrefix.isEmpty,
              let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: teamPrefix + appGroupSuffix)
        else { return nil }
        return WidgetSnapshotStore(directory: url)
    }

    public func write(_ snapshot: WidgetSnapshot) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(snapshot).write(to: directory.appendingPathComponent(Self.fileName), options: .atomic)
    }

    public func read() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(Self.fileName)) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
