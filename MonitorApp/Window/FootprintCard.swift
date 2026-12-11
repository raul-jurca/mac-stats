import MonitorCore
import SwiftUI

/// "Monitor footprint": the monitor's own use, the update interval and pause-when-hidden.
/// Its own usage comes from the process snapshot (the monitor is one of the processes), so it
/// costs no extra read.
struct FootprintCard: View {
    @Bindable var model: AppModel

    var body: some View {
        let own = model.store.processes?.processes.first { $0.pid == getpid() }
        let summary = own.map { FootprintSummary(usage: $0) }
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Monitor footprint")
                    .font(.system(size: 20, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let summary {
                    Text(summary.withinBudget ? "Efficient mode" : "Over budget")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.vertical, 3)
                        .padding(.horizontal, 10)
                        .background((summary.withinBudget ? Theme.green : Theme.orange).opacity(0.18), in: Capsule())
                        .foregroundStyle(summary.withinBudget ? Theme.green : Theme.orange)
                }
            }
            HStack(alignment: .top) {
                stat("Processor", summary?.cpuText ?? "—")
                stat("Memory", summary?.memoryText ?? "—")
                stat("Energy", summary.map { energyText($0.energy) } ?? "—")
            }
            VStack(spacing: 0) {
                Divider().overlay(Theme.separator)
                HStack {
                    GlyphImage(name: Glyph.interval.rawValue, size: 16).foregroundStyle(Theme.secondaryText)
                    Text("Update interval")
                    Spacer()
                    Picker("Update interval", selection: $model.preferences.fastInterval) {
                        ForEach(FastInterval.allCases, id: \.self) { Text("\($0.rawValue) s").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 180)
                }
                .frame(minHeight: 52)
                Divider().overlay(Theme.separator)
                HStack {
                    GlyphImage(name: Glyph.pause.rawValue, size: 16).foregroundStyle(Theme.secondaryText)
                    Text("Pause when the window is hidden")
                    Spacer()
                    Toggle("Pause when the window is hidden", isOn: $model.preferences.pauseWhenHidden)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .tint(Theme.green)
                }
                .frame(minHeight: 52)
            }
            .font(.system(size: 17))
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 24)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
    }

    private func stat(_ title: LocalizedStringResource, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
            Text(value).font(.system(size: 17, weight: .semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func energyText(_ energy: FootprintSummary.Energy) -> String {
        switch energy {
        case .veryLow: String(localized: "Very low")
        case .low: String(localized: "Low")
        case .moderate: String(localized: "Moderate")
        }
    }
}
