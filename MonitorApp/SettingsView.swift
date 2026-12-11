import MonitorCore
import SwiftUI

/// Settings window (⌘,): general behaviour, the menu bar values and the info bar values.
struct SettingsView: View {
    @Bindable var model: AppModel
    /// nil in builds without updates configured; the toggle is hidden then.
    var updater: Updater?
    @State private var automaticUpdateChecks = false

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { general }
            Tab("Menu Bar", image: Glyph.menuBar.rawValue) { menuBar }
            Tab("Info Bar", image: Glyph.customize.rawValue) { infoBar }
        }
        .frame(width: 460)
        .scenePadding()
    }

    private var general: some View {
        Form {
            Toggle("Open at login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            Picker("Update interval", selection: $model.preferences.fastInterval) {
                ForEach(FastInterval.allCases, id: \.self) { Text("\($0.rawValue) s").tag($0) }
            }
            .pickerStyle(.segmented)
            Toggle("Pause when the window is hidden", isOn: $model.preferences.pauseWhenHidden)
            if let updater, updater.isAvailable {
                Toggle("Check for updates automatically", isOn: $automaticUpdateChecks)
                    .onAppear { automaticUpdateChecks = updater.automaticallyChecks }
                    .onChange(of: automaticUpdateChecks) { _, on in updater.automaticallyChecks = on }
            }
            Label {
                Text("Desktop widgets show a snapshot refreshed about every 30 minutes, not live values.")
            } icon: {
                GlyphImage(name: Glyph.widgets.rawValue, size: 16)
            }
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }

    private var menuBar: some View {
        Form {
            Section("Shown in the menu bar") {
                ForEach(Metric.menuBarOrder, id: \.self) { metric in
                    Toggle(isOn: Binding(get: { model.preferences.menuBar.contains(metric) },
                                         set: { _ in model.preferences.toggleMenuBar(metric) })) {
                        Text(metric.title)
                    }
                }
            }
            Button("Restore defaults") { model.preferences.restoreMenuBarDefaults() }
        }
        .formStyle(.grouped)
    }

    private var infoBar: some View {
        Form {
            Section("Values shown in the bar") {
                ForEach(Metric.allCases, id: \.self) { metric in
                    Toggle(isOn: Binding(get: { model.preferences.windowBar.contains(metric) },
                                         set: { _ in model.preferences.toggleWindowBar(metric) })) {
                        Text(metric.title)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
