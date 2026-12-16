import Foundation

/// Machine facts the per-app shares are computed against.
public struct AppContext: Equatable, Sendable {
    public var coreCount: Int
    public var totalMemory: UInt64

    public init(coreCount: Int, totalMemory: UInt64) {
        self.coreCount = coreCount
        self.totalMemory = totalMemory
    }

    public static let current = AppContext(coreCount: ProcessInfo.processInfo.processorCount,
                                           totalMemory: ProcessInfo.processInfo.physicalMemory)
}

extension AppUsage {
    /// The app's first process (lowest pid): the one launched first, normally the main executable.
    public var mainPid: Int32 { pids.min() ?? 0 }
    public var diskPerSecond: Double { diskReadPerSecond + diskWritePerSecond }
}

/// One row of the app list.
public struct AppRow: Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var initials: String
    public var bundlePath: String?
    public var pid: Int32
    public var threads: Int
    /// Processor as a share of the whole machine, e.g. "18.4%".
    public var cpuText: String
    /// Impact relative to the top app (the top app fills the bar).
    public var impactFraction: Double

    /// `topImpact` is the impact that fills the bar: pass the busiest app's when `apps` is only a
    /// part of the list. Without it, the busiest of `apps` fills the bar.
    public static func rows(_ apps: [AppUsage], context: AppContext, topImpact: Double? = nil,
                            locale: Locale = .autoupdatingCurrent) -> [AppRow] {
        let top = topImpact ?? apps.map(\.impact).max() ?? 0
        return apps.map { app in
            AppRow(id: app.id, name: app.name, initials: initials(app.name), bundlePath: app.bundlePath,
                   pid: app.mainPid, threads: app.threads,
                   cpuText: Format.decimal(share(app.cpuCores, context) * 100, digits: 1, locale: locale) + "%",
                   impactFraction: top > 0 ? app.impact / top : 0)
        }
    }

    /// Two letters: first letters of the first two words, else the first two letters.
    static func initials(_ name: String) -> String {
        let words = name.split { !$0.isLetter && !$0.isNumber }
        let letters = words.count >= 2 ? words.prefix(2).compactMap(\.first).map(String.init).joined()
                                       : String((words.first ?? Substring(name)).prefix(2))
        return letters.uppercased()
    }

    static func share(_ cpuCores: Double, _ context: AppContext) -> Double {
        context.coreCount > 0 ? cpuCores / Double(context.coreCount) : 0
    }
}

/// The details panel for the selected app.
public struct AppDetail: Equatable, Sendable {
    public enum MeterKind: Equatable, Sendable { case processor, memory, energy, disk }

    public enum Caption: Equatable, Sendable {
        case ofTotalCapacity
        case ofTotalMemory(String)
        case ofAppsEnergy
        case ofAppsDisk
    }

    public struct Meter: Equatable, Sendable, Identifiable {
        public var metric: MeterKind
        public var valueText: String
        public var fraction: Double
        public var caption: Caption
        public var id: MeterKind { metric }
    }

    public var row: AppRow
    public var meters: [Meter]
    public var isHighUsage: Bool
    public var processCount: Int
    public var wattsText: String
    public var diskText: String

    public init(app: AppUsage, allApps: [AppUsage], context: AppContext, locale: Locale = .autoupdatingCurrent) {
        func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
        let cpuShare = AppRow.share(app.cpuCores, context)
        let totalWatts = allApps.reduce(0) { $0 + $1.watts }
        let totalDisk = allApps.reduce(0) { $0 + $1.diskPerSecond }
        let energyShare = totalWatts > 0 ? app.watts / totalWatts : 0
        let gb = Format.gibibyte
        let diskText = Format.decimal(app.diskPerSecond / Format.mebibyte, digits: 1, locale: locale) + " MB/s"
        let wattsText = Format.decimal(app.watts, digits: 1, locale: locale) + " W"

        row = AppRow.rows([app], context: context, locale: locale)[0]
        meters = [
            Meter(metric: .processor, valueText: Format.decimal(cpuShare * 100, digits: 1, locale: locale) + "%",
                  fraction: clamp(cpuShare), caption: .ofTotalCapacity),
            Meter(metric: .memory, valueText: Format.decimal(Double(app.memory) / gb, digits: 1, locale: locale) + " GB",
                  fraction: clamp(context.totalMemory > 0 ? Double(app.memory) / Double(context.totalMemory) : 0),
                  caption: .ofTotalMemory(Format.decimal(Double(context.totalMemory) / gb, digits: 0, locale: locale) + " GB")),
            Meter(metric: .energy, valueText: wattsText, fraction: clamp(energyShare), caption: .ofAppsEnergy),
            Meter(metric: .disk, valueText: diskText, fraction: clamp(totalDisk > 0 ? app.diskPerSecond / totalDisk : 0),
                  caption: .ofAppsDisk),
        ]
        isHighUsage = cpuShare >= 0.25 || (allApps.count > 1 && energyShare >= 0.25 && app.watts >= 1)
        processCount = app.pids.count
        self.wattsText = wattsText
        self.diskText = diskText
    }

    /// Busy-core history converted to share of the whole machine, for the chart.
    public static func historyShares(_ history: RingBuffer<Double>, coreCount: Int) -> [Double] {
        history.elements.map { coreCount > 0 ? min($0 / Double(coreCount), 1) : 0 }
    }
}
