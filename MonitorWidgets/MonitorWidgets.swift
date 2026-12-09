import SwiftUI
import WidgetKit

// Placeholder widget bundle (phase 5). The real widgets read a snapshot the app writes to
// the App Group container; the system limits reloads to a few dozen a day, so the view
// always shows when the snapshot was taken.

struct SnapshotEntry: TimelineEntry {
    let date: Date
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        completion(Timeline(entries: [SnapshotEntry(date: .now)], policy: .never))
    }
}

struct SummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "summary", provider: SnapshotProvider()) { entry in
            Text("Updated \(entry.date, style: .time)")
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("System summary")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct MonitorWidgets: WidgetBundle {
    var body: some Widget { SummaryWidget() }
}
