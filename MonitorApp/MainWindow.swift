import MonitorCore
import SwiftUI

/// The main window's content (design: Aplicatii3D), hosted by `MainWindowController`.
struct MainWindowRoot: View {
    let model: AppModel

    var body: some View {
        Group {
            // A hidden window's views would still re-render on every reading; while paused,
            // drop them (the selection lives in the model, so it survives).
            if model.windowState == .hidden && model.preferences.pauseWhenHidden {
                Theme.background
            } else {
                MainWindowContent(model: model)
            }
        }
            .frame(minWidth: 760, minHeight: 560)
            .background(WindowVisibilityReporter(model: model))
            .preferredColorScheme(.dark)
    }
}

struct MainWindowContent: View {
    @Bindable var model: AppModel
    @State var editingBar = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                WindowHeader(model: model)
                InfoBar(model: model, editing: $editingBar)
                if editingBar { InfoBarEditor(model: model) }
                WindowColumns(model: model)
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
        .background(Theme.background)
        .foregroundStyle(.white)
    }
}

struct WindowHeader: View {
    let model: AppModel

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Active apps")
                .font(.system(size: 34, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 8) {
                Circle().fill(model.isPaused ? Theme.secondaryText : Theme.green).frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(status)
            }
            .font(.system(size: 15))
            .foregroundStyle(Theme.secondaryText)
        }
    }

    private var status: String {
        let processes = model.store.processes?.totalProcessCount ?? 0
        let apps = model.openAppCount
        let live = model.isPaused ? String(localized: "Paused") : String(localized: "Live")
        return "\(live) · " + String(localized: "\(processes) processes") + ", " + String(localized: "\(apps) open apps")
    }
}

/// The opaque info bar (plan: opaque to keep redraws cheap; no glass here).
struct InfoBar: View {
    let model: AppModel
    @Binding var editing: Bool

    var body: some View {
        let values = model.store.values
        let items = values.infoBarItems(model.preferences)
        HStack(spacing: 4) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        GlyphImage(name: item.metric.glyph, size: 13)
                        Text(item.metric.title)
                    }
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                    if values.availability(item.metric) == .unavailable {
                        Text("Not available")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(minHeight: 22)
                            .help(Text(unavailableReason(item.metric)))
                    } else {
                        Text(item.text)
                            .font(.system(size: 17, weight: .semibold))
                            .monospacedDigit()
                    }
                    PercentBar(fraction: item.fraction).padding(.top, 4)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 14)
                .frame(minWidth: 104, maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.metric.title))
                .accessibilityValue(values.availability(item.metric) == .unavailable
                                    ? Text(unavailableReason(item.metric)) : Text(item.text))
            }
            Button { editing.toggle() } label: {
                if editing {
                    Text("Done")
                } else {
                    HStack(spacing: 6) {
                        GlyphImage(name: Glyph.customize.rawValue, size: 15)
                        Text("Customize")
                    }
                }
            }
                .buttonStyle(PillButtonStyle())
                .accessibilityHint(Text("Choose which values the bar shows"))
        }
        .padding(8)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 32))
        .overlay(RoundedRectangle(cornerRadius: 32).stroke(Theme.selected, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Info bar"))
    }
}

struct InfoBarEditor: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Values shown in the bar")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            FlowLayout(spacing: 8) {
                ForEach(Metric.allCases, id: \.self) { metric in
                    let on = model.preferences.windowBar.contains(metric)
                    Button {
                        model.preferences.toggleWindowBar(metric)
                    } label: {
                        HStack(spacing: 6) {
                            if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)) }
                            Text(metric.title)
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(on ? Theme.accent.opacity(0.24) : Theme.raised, in: Capsule())
                        .foregroundStyle(on ? Theme.accentText : .white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
    }
}

/// Left: app list (and the footprint card); right: details for the selected app.
struct WindowColumns: View {
    let model: AppModel

    var body: some View {
        // Once per reading: both columns need it, and sorting by name is not free.
        let listed = model.listedApps
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 20) {
                leftColumn(listed).frame(width: 400)
                AppDetailsPanel(model: model, listed: listed).frame(minWidth: 520)
            }
            VStack(spacing: 20) {
                leftColumn(listed)
                AppDetailsPanel(model: model, listed: listed)
            }
        }
    }

    private func leftColumn(_ listed: [AppUsage]) -> some View {
        VStack(spacing: 20) {
            AppListSection(model: model, listed: listed)
            FootprintCard(model: model)
        }
    }
}

/// Why a value is missing, for tooltips and VoiceOver.
func unavailableReason(_ metric: Metric) -> LocalizedStringResource {
    switch metric {
    case .battery: "This Mac has no battery."
    case .fans: "This Mac has no fans, or does not report them."
    case .temperature: "This Mac does not report temperatures to apps."
    case .gpu: "This Mac does not report graphics use to apps."
    default: "Not available on this Mac."
    }
}
