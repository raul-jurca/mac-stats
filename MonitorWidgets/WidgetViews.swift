import MonitorCore
import SwiftUI
import WidgetKit

// Widget views (design: Widgeturi). Also compiled into the app in Debug so they can be
// rendered with --render-snapshots.

enum WidgetTheme {
    static let accent = Color(red: 0, green: 0x91 / 255, blue: 1)
    static let card = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255)
    static let secondary = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.6)
    static let track = Color.white.opacity(0.18)
    static let separator = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
}

struct WidgetBar: View {
    var fraction: Double?
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(WidgetTheme.track)
                Capsule().fill(WidgetTheme.accent).frame(width: proxy.size.width * (fraction ?? 0))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

func widgetTitle(_ metric: Metric) -> LocalizedStringResource {
    switch metric {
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

func widgetPercent(_ fraction: Double?) -> String { fraction.map { Format.percent($0) } ?? "—" }

/// "Updated 14:05": widgets are snapshots, so they always say when (plan section 8).
struct UpdatedLabel: View {
    let date: Date
    var body: some View {
        Text("Updated \(date.formatted(date: .omitted, time: .shortened))")
            .font(.system(size: 11))
            .foregroundStyle(WidgetTheme.secondary)
    }
}

/// Before the app has written its first snapshot (fresh install, or a build without an App Group).
struct WidgetEmptyView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Mac Stats").font(.system(size: 13, weight: .semibold)).foregroundStyle(WidgetTheme.secondary)
            Spacer(minLength: 0)
            Text("Open Mac Stats to see values here.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct SmallWidgetView: View {
    let snapshot: WidgetSnapshot
    let metric: Metric

    var body: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 5) {
                GlyphImage(name: metric.glyph, size: 14)
                Text(widgetTitle(metric))
            }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WidgetTheme.secondary)
            Spacer(minLength: 4)
            Text(widgetPercent(snapshot.fractions[metric]))
                .font(.system(size: 34, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
            Spacer(minLength: 4)
            WidgetBar(fraction: snapshot.fractions[metric])
            Text(subtitle).font(.system(size: 12)).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
            UpdatedLabel(date: snapshot.date)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        switch metric {
        case .cpu:
            return snapshot.temperature.map(Format.celsius) ?? ""
        case .memory:
            guard let used = snapshot.memoryUsed, let total = snapshot.memoryTotal else { return "" }
            let gb = 1_073_741_824.0
            return String(localized: "\(Format.decimal(Double(used) / gb, digits: 1)) GB of \(Format.decimal(Double(total) / gb, digits: 0)) GB")
        default:
            return ""
        }
    }
}

struct MediumWidgetView: View {
    let snapshot: WidgetSnapshot
    let metrics: [Metric]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Overview").font(.system(size: 13, weight: .semibold)).foregroundStyle(WidgetTheme.secondary)
                Spacer()
                UpdatedLabel(date: snapshot.date)
            }
            Spacer(minLength: 0)
            ForEach(metrics, id: \.self) { metric in
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        GlyphImage(name: metric.glyph, size: 14).foregroundStyle(WidgetTheme.secondary)
                        Text(widgetTitle(metric)).lineLimit(1)
                    }
                    .frame(width: 116, alignment: .leading)
                    WidgetBar(fraction: snapshot.fractions[metric])
                    Text(widgetPercent(snapshot.fractions[metric]))
                        .fontWeight(.semibold).monospacedDigit().frame(width: 44, alignment: .trailing)
                }
                .font(.system(size: 15))
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(.white)
    }
}

struct LargeWidgetView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Apps by usage").font(.system(size: 13, weight: .semibold)).foregroundStyle(WidgetTheme.secondary)
                Spacer()
                Text("Processor").font(.system(size: 12)).foregroundStyle(WidgetTheme.secondary)
            }
            if snapshot.topApps.isEmpty {
                Spacer()
                Text("Open Mac Stats to collect app data.").foregroundStyle(WidgetTheme.secondary)
                Spacer()
            } else {
                VStack(spacing: 0) {
                    ForEach(snapshot.topApps.indices, id: \.self) { index in
                        let app = snapshot.topApps[index]
                        VStack(spacing: 0) {
                            Rectangle().fill(WidgetTheme.separator).frame(height: 1)
                            HStack(spacing: 12) {
                                Text(app.name).frame(width: 124, alignment: .leading).lineLimit(1)
                                WidgetBar(fraction: min(app.cpuShare * 4, 1))
                                Text(Format.percent(app.cpuShare)).fontWeight(.semibold).monospacedDigit()
                                    .frame(width: 44, alignment: .trailing)
                            }
                            .font(.system(size: 15))
                            .frame(maxHeight: .infinity)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            UpdatedLabel(date: snapshot.date)
        }
        .foregroundStyle(.white)
    }
}
