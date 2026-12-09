import AppIntents
import MonitorCore
import SwiftUI
import WidgetKit

// Desktop widgets (plan phase 5): small (one value), medium (four values), large (top seven apps).
// They read the snapshot the app writes to the App Group container; the app reloads them at most
// every 30 minutes, inside WidgetKit's daily budget.

enum WidgetMetric: String, AppEnum {
    case cpu, memory, gpu, temperature, battery, network, storage, fans

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Value"
    static let caseDisplayRepresentations: [WidgetMetric: DisplayRepresentation] = [
        .cpu: "Processor", .memory: "Memory", .gpu: "Graphics", .temperature: "Temperature",
        .battery: "Battery", .network: "Network", .storage: "Storage", .fans: "Fans",
    ]

    var metric: Metric { Metric(rawValue: rawValue) ?? .cpu }
}

struct SmallWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Value"
    static let description = IntentDescription("Choose the value the widget shows.")
    @Parameter(title: "Value", default: .cpu) var metric: WidgetMetric
}

struct MediumWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Values"
    static let description = IntentDescription("Choose the four values the widget shows.")
    @Parameter(title: "First", default: .cpu) var first: WidgetMetric
    @Parameter(title: "Second", default: .memory) var second: WidgetMetric
    @Parameter(title: "Third", default: .gpu) var third: WidgetMetric
    @Parameter(title: "Fourth", default: .battery) var fourth: WidgetMetric

    var metrics: [Metric] { [first, second, third, fourth].map(\.metric) }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// nil until the app has written a snapshot: the widget then says so instead of showing
    /// sample numbers as if they were real.
    let snapshot: WidgetSnapshot?
    /// The values the user chose for this widget instance.
    var metrics: [Metric] = [.cpu, .memory, .gpu, .battery]
}

enum SharedSnapshot {
    static func load() -> WidgetSnapshot? {
        let prefix = Bundle.main.object(forInfoDictionaryKey: "AppGroupTeamPrefix") as? String
        return WidgetSnapshotStore.shared(teamPrefix: prefix)?.read()
    }

    static func timeline<Entry>(_ make: (WidgetSnapshot?) -> Entry) -> Timeline<Entry> {
        // .never: the app asks for reloads when it has a new snapshot.
        Timeline(entries: [make(load())], policy: .never)
    }
}

struct SmallProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .placeholder) }
    func snapshot(for configuration: SmallWidgetIntent, in context: Context) async -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: SharedSnapshot.load(), metrics: [configuration.metric.metric])
    }
    func timeline(for configuration: SmallWidgetIntent, in context: Context) async -> Timeline<SnapshotEntry> {
        SharedSnapshot.timeline { SnapshotEntry(date: .now, snapshot: $0, metrics: [configuration.metric.metric]) }
    }
}

struct MediumProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .placeholder) }
    func snapshot(for configuration: MediumWidgetIntent, in context: Context) async -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: SharedSnapshot.load(), metrics: configuration.metrics)
    }
    func timeline(for configuration: MediumWidgetIntent, in context: Context) async -> Timeline<SnapshotEntry> {
        SharedSnapshot.timeline { SnapshotEntry(date: .now, snapshot: $0, metrics: configuration.metrics) }
    }
}

struct LargeProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .placeholder) }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: SharedSnapshot.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        completion(SharedSnapshot.timeline { SnapshotEntry(date: .now, snapshot: $0) })
    }
}

struct SmallWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "small", intent: SmallWidgetIntent.self, provider: SmallProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    SmallWidgetView(snapshot: snapshot, metric: entry.metrics.first ?? .cpu)
                } else {
                    WidgetEmptyView()
                }
            }
                .containerBackground(WidgetTheme.card, for: .widget)
        }
        .configurationDisplayName("One value")
        .description("A single value, such as processor or memory.")
        .supportedFamilies([.systemSmall])
    }
}

struct MediumWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "medium", intent: MediumWidgetIntent.self, provider: MediumProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    MediumWidgetView(snapshot: snapshot, metrics: entry.metrics)
                } else {
                    WidgetEmptyView()
                }
            }
                .containerBackground(WidgetTheme.card, for: .widget)
        }
        .configurationDisplayName("Overview")
        .description("Four values with bars.")
        .supportedFamilies([.systemMedium])
    }
}

struct LargeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "large", provider: LargeProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    LargeWidgetView(snapshot: snapshot)
                } else {
                    WidgetEmptyView()
                }
            }
                .containerBackground(WidgetTheme.card, for: .widget)
        }
        .configurationDisplayName("Apps by usage")
        .description("The seven apps using the most processor.")
        .supportedFamilies([.systemLarge])
    }
}

@main
struct MonitorWidgets: WidgetBundle {
    var body: some Widget {
        SmallWidget()
        MediumWidget()
        LargeWidget()
    }
}
