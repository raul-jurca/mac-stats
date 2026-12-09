import MonitorCore
import SwiftUI

/// The status item: only the percentages the user chose, e.g. "CPU 37%  RAM 70%  BAT 82%".
struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        let items = model.store.values.menuBarItems(model.preferences)
        Text(items.isEmpty ? "Monitor" : items.map { "\($0.short) \($0.percent)" }.joined(separator: "  "))
            .monospacedDigit()
            .accessibilityLabel(Text(accessibilityText(items)))
    }

    private func accessibilityText(_ items: [MetricValues.MenuBarItem]) -> String {
        guard !items.isEmpty else { return String(localized: "System monitor") }
        return items.map { "\(String(localized: $0.metric.title)) \($0.percent)" }.joined(separator: ", ")
    }
}
