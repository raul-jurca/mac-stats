import Charts
import MonitorCore
import SwiftUI

/// Details for the selected app: meters with percentage bars, processor history and facts.
struct AppDetailsPanel: View {
    @Bindable var model: AppModel
    let listed: [AppUsage]

    var body: some View {
        let apps = model.store.processes?.apps ?? []
        Group {
            if let id = model.selectedAppID(in: listed), let app = listed.first(where: { $0.id == id }) {
                content(app: app, apps: apps)
            } else {
                Text("No app selected")
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
    }

    @ViewBuilder
    private func content(app: AppUsage, apps: [AppUsage]) -> some View {
        let detail = AppDetail(app: app, allApps: apps, context: .current)
        VStack(alignment: .leading, spacing: 20) {
            header(detail)
            AppActions(model: model, app: app)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                ForEach(detail.meters) { MeterCard(meter: $0) }
            }
            history(app: app)
            facts(detail)
        }
    }

    private func header(_ detail: AppDetail) -> some View {
        HStack(spacing: 16) {
            AppIcon(name: detail.row.name, initials: detail.row.initials, bundlePath: detail.row.bundlePath, size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(detail.row.name)
                    .font(.system(size: 28, weight: .bold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text(meta(detail))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Text(detail.isHighUsage ? "High usage" : "Normal usage")
                .font(.system(size: 13, weight: .semibold))
                .padding(.vertical, 4)
                .padding(.horizontal, 12)
                .background(detail.isHighUsage ? Theme.orange.opacity(0.18) : Theme.selected, in: Capsule())
                .foregroundStyle(detail.isHighUsage ? Theme.orange : .white)
        }
    }

    private func meta(_ detail: AppDetail) -> String {
        var parts: [String] = []
        if let launch = NSRunningApplication(processIdentifier: detail.row.pid)?.launchDate {
            parts.append(String(localized: "Started: \(launch.formatted(date: .omitted, time: .shortened))"))
        }
        parts.append(String(localized: "\(detail.processCount) processes"))
        parts.append("Apple Silicon")
        return parts.joined(separator: " · ")
    }

    private func history(app: AppUsage) -> some View {
        let shares = model.store.appCPUHistory[app.id].map {
            AppDetail.historyShares($0, coreCount: AppContext.current.coreCount)
        } ?? []
        let seconds = shares.count * model.preferences.fastInterval.rawValue
        return VStack(alignment: .leading, spacing: 12) {
            Text("Processor · last \(seconds) seconds")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            Chart(Array(shares.enumerated()), id: \.offset) { point in
                LineMark(x: .value("Sample", point.offset), y: .value("Processor", point.element))
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine().foregroundStyle(Theme.separator)
                }
            }
            .chartYScale(domain: 0...max(shares.max() ?? 0.01, 0.01) * 1.2)
            .chartXScale(domain: 0...max(shares.count - 1, 1))
            .frame(height: 120)
            .accessibilityLabel(Text("Processor use over time for the selected app"))
        }
    }

    private func facts(_ detail: AppDetail) -> some View {
        let items: [(LocalizedStringResource, String)] = [
            ("Process ID", String(detail.row.pid)),
            ("Threads", String(detail.row.threads)),
            ("Disk activity", detail.diskText),
            ("Power", detail.wattsText),
            ("Helper processes", String(max(detail.processCount - 1, 0))),
            ("Kind", detail.row.bundlePath == nil ? String(localized: "Background process") : String(localized: "App")),
        ]
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 24)], spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                VStack(spacing: 0) {
                    Divider().overlay(Theme.separator)
                    HStack {
                        Text(items[index].0).foregroundStyle(Theme.secondaryText)
                        Spacer()
                        Text(items[index].1).fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.system(size: 15))
                    .frame(minHeight: 44)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct MeterCard: View {
    let meter: AppDetail.Meter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    GlyphImage(name: meter.metric.glyph, size: 15)
                    Text(title)
                }
                .font(.system(size: 15)).foregroundStyle(Theme.secondaryText)
                Spacer()
                Text(meter.valueText).font(.system(size: 22, weight: .bold)).monospacedDigit()
            }
            HStack(spacing: 12) {
                PercentBar(fraction: meter.fraction, height: 8)
                Text(Format.percent(meter.fraction))
                    .font(.system(size: 17, weight: .semibold))
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            Text(caption).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
        }
        .padding(16)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text("\(meter.valueText), \(Format.percent(meter.fraction)) \(String(localized: caption))"))
    }

    private var title: LocalizedStringResource {
        switch meter.metric {
        case .processor: "Processor"
        case .memory: "Memory"
        case .energy: "Energy"
        case .disk: "Disk"
        }
    }

    private var caption: LocalizedStringResource {
        switch meter.caption {
        case .ofTotalCapacity: "of total capacity"
        case .ofTotalMemory(let total): "of \(total)"
        case .ofAppsEnergy: "of app energy use"
        case .ofAppsDisk: "of app disk activity"
        }
    }
}

/// "Force Quit" (after confirmation) and "Show in Finder". The only Liquid Glass in the window:
/// these buttons rarely redraw (plan section 5).
struct AppActions: View {
    let model: AppModel
    let app: AppUsage
    /// Captured when "Force Quit" is pressed: confirming acts on exactly these processes, even
    /// if the selection changes or the app exits while the dialog is open.
    @State private var request: ForceQuitRequest?
    @State private var failure: String?

    var body: some View {
        let executable = model.store.processes?.processes.first { $0.pid == app.mainPid }?.path ?? ""
        let finderPath = app.finderPath(executable: executable)
        GlassEffectContainer {
            HStack(spacing: 8) {
                Button {
                    request = ForceQuitRequest(app: app, ownPid: getpid(), isRunningApp: Self.isRunningApp,
                                               startTime: ProcessIdentity.startTime(pid:))
                } label: {
                    HStack(spacing: 7) {
                        GlyphImage(name: Glyph.forceQuit.rawValue, size: 17)
                        Text("Force Quit")
                    }
                }
                    .buttonStyle(GlassPillStyle(foreground: Theme.red))
                    .disabled(target == .refuse)
                    .help(target == .refuse ? Text("Part of macOS or of Mac Stats itself. Use Activity Monitor if you must end it.") : Text(""))
                    .accessibilityHint(target == .refuse ? Text("Part of macOS or of Mac Stats itself. Use Activity Monitor if you must end it.") : Text(""))
                Button {
                    if let finderPath { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: finderPath)]) }
                } label: {
                    HStack(spacing: 7) {
                        GlyphImage(name: Glyph.showInFinder.rawValue, size: 17)
                        Text("Show in Finder")
                    }
                }
                .buttonStyle(GlassPillStyle(foreground: .white))
                .disabled(finderPath == nil)
            }
        }
        .confirmationDialog(Text("Force quit \(request?.name ?? app.name)?"),
                            isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }),
                            presenting: request) { request in
            Button("Force Quit", role: .destructive) { forceQuit(request) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Unsaved changes in this app will be lost.")
        }
        .alert(Text("Could not force quit \(app.name)"), isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    private static func isRunningApp(_ pid: Int32) -> Bool { NSRunningApplication(processIdentifier: pid) != nil }

    private var target: ForceQuitTarget {
        ForceQuitTarget.resolve(app, ownPid: getpid(), isRunningApp: Self.isRunningApp)
    }

    private func forceQuit(_ request: ForceQuitRequest) {
        // Only processes that are still the ones captured; nothing if the app already exited.
        guard let target = request.confirmed(startTime: ProcessIdentity.startTime(pid:)) else { return }
        switch target {
        case .refuse:
            return
        case .terminateApp(let pid):
            if NSRunningApplication(processIdentifier: pid)?.forceTerminate() != true {
                failure = String(localized: "The app did not respond to the request.")
            }
        case .kill(let pids):
            let failed = pids.filter { Darwin.kill($0, SIGKILL) != 0 }
            if !failed.isEmpty {
                failure = String(localized: "It belongs to another user or to the system. Use Activity Monitor with administrator rights.")
            }
        }
    }
}

struct GlassPillStyle: ButtonStyle {
    var foreground: Color
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.system(size: 17, weight: .semibold))
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .foregroundStyle(foreground.opacity(isEnabled ? 1 : 0.4))
            .contentShape(Capsule())
        if reduceTransparency {
            label.background(Theme.raised, in: Capsule())
        } else {
            label.glassEffect(.regular.interactive(), in: Capsule())
        }
    }
}
