import MonitorCore
import SwiftUI

/// The panel under the status item (design: BaraMeniu): one switch per value, restore defaults,
/// then open window, launch at login and quit.
struct MenuBarPanel: View {
    @Bindable var model: AppModel
    var openWindow: () -> Void = {}
    var openSettings: () -> Void = {}
    /// nil when updates are not configured in this build.
    var checkForUpdates: (() -> Void)?

    var body: some View {
        let values = model.store.values
        VStack(alignment: .leading, spacing: 8) {
            Text("Shown in the menu bar")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Metric.menuBarOrder, id: \.self) { metric in
                    Divider().overlay(Color.white.opacity(0.14))
                    Toggle(isOn: Binding(
                        get: { model.preferences.menuBar.contains(metric) },
                        set: { _ in model.preferences.toggleMenuBar(metric) })) {
                        HStack {
                            GlyphImage(name: metric.glyph, size: 15).foregroundStyle(Theme.secondaryText)
                            Text(metric.title)
                            Spacer()
                            Text(values.availability(metric) == .unavailable
                                 ? String(localized: "n/a")
                                 : values.fraction(metric).map { Format.percent($0) } ?? "—")
                                .foregroundStyle(Theme.secondaryText)
                                .monospacedDigit()
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(Theme.green)
                    .frame(minHeight: 44)
                }
            }
            Button {
                model.preferences.restoreMenuBarDefaults()
            } label: {
                Text("Restore defaults").frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            Text("Default: processor, memory and battery")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity)

            Divider().overlay(Color.white.opacity(0.14))
            Button("Open Monitor…") { openWindow() }
                .keyboardShortcut("o")
            Button("Settings…") { openSettings() }
                .keyboardShortcut(",")
            if let checkForUpdates {
                Button("Check for Updates…") { checkForUpdates() }
            }
            Toggle("Open at login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                .toggleStyle(.checkbox)
            Button("Quit Mac Stats") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .padding(16)
        .frame(width: 320)
        .onAppear { model.panelOpen = true }
        .onDisappear { model.panelOpen = false }
    }
}
