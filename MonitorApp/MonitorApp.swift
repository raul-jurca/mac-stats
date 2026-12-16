import MonitorCore
import SwiftUI

@main
struct MonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // The status item, its panel and the main window are AppKit-hosted (see
        // StatusItemController); SwiftUI provides the Settings window (⌘,).
        Settings {
            SettingsView(model: delegate.model, updater: delegate.updater)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var statusItem: StatusItemController?
    private lazy var mainWindow = MainWindowController(model: model)
    let updater = Updater()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // The Dock icon follows the app's windows (main window, Settings, update prompts).
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(windowsChanged), name: NSWindow.willCloseNotification, object: nil)
        center.addObserver(self, selector: #selector(windowsChanged), name: NSWindow.didBecomeKeyNotification, object: nil)
        statusItem = StatusItemController(model: model,
                                          openWindow: { [weak self] in self?.mainWindow.show() },
                                          openSettings: { AppDelegate.openSettings() },
                                          checkForUpdates: updater.isAvailable ? { [weak self] in self?.updater.checkForUpdates() } : nil)
        if LaunchArguments.showWindow { mainWindow.show() }
        LaunchArguments.apply()
        #if DEBUG
        startDebugSnapshots()
        #endif
    }

    @objc private func windowsChanged() {
        // After the run loop turn, so a closing window is already off screen.
        DispatchQueue.main.async { AppDelegate.updateActivationPolicy() }
    }

    static func updateActivationPolicy() {
        let open = NSApp.windows.filter {
            $0.styleMask.contains(.titled) && ($0.isVisible || $0.isMiniaturized)
        }.count
        let policy: NSApplication.ActivationPolicy = ActivationPolicyChoice(openWindows: open) == .regular ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { mainWindow.show() }
        return true
    }

    /// Opens the SwiftUI Settings scene through its own app-menu item (the item SwiftUI adds
    /// with ⌘,), which works from AppKit code without a SwiftUI environment.
    static func openSettings() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        let appMenu = NSApp.mainMenu?.items.first?.submenu
        if let item = appMenu?.items.first(where: { $0.keyEquivalent == "," }), let action = item.action {
            NSApp.sendAction(action, to: item.target, from: item)
        } else {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    #if DEBUG
    private func startDebugSnapshots() {
        let model = model
        DebugSnapshots.run(model: model) { [
            ("menubar-label", AnyView(Text(MenuBarText.make(store: model.store, preferences: model.preferences).0)
                .monospacedDigit().padding(6).background(Color.black)), CGSize(width: 360, height: 30)),
            ("menubar-panel", AnyView(MenuBarPanel(model: model).background(Theme.card)), CGSize(width: 320, height: 600)),
            ("window", AnyView(MainWindowContent(model: model, editingBar: !DebugSampleData.isRequested)), CGSize(width: 1280, height: 900)),
            ("infobar", AnyView(InfoBar(model: model, editing: .constant(false)).frame(width: 1240).padding(10).background(Color.black)), CGSize(width: 1260, height: 100)),
            ("widget-empty", AnyView(WidgetEmptyView().padding(16).frame(width: 180, height: 180).background(WidgetTheme.card)), CGSize(width: 180, height: 180)),
            ("widget-small", AnyView(SmallWidgetView(snapshot: .placeholder, metric: .memory).padding(16).frame(width: 180, height: 180).background(WidgetTheme.card)), CGSize(width: 180, height: 180)),
            ("widget-medium", AnyView(MediumWidgetView(snapshot: .placeholder, metrics: [.cpu, .memory, .gpu, .battery]).padding(16).frame(width: 376, height: 180).background(WidgetTheme.card)), CGSize(width: 376, height: 180)),
            ("widget-large", AnyView(LargeWidgetView(snapshot: WidgetSnapshot(values: model.store.values, apps: model.store.processes?.apps ?? [], context: .current)).padding(16).frame(width: 376, height: 376).background(WidgetTheme.card)), CGSize(width: 376, height: 376)),
            ("footprint", AnyView(FootprintCard(model: model).frame(width: 400).padding(10).background(Color.black)), CGSize(width: 420, height: 400)),
            ("details", AnyView(AppDetailsPanel(model: model, listed: model.listedApps).frame(width: 820).padding(10).background(Color.black)), CGSize(width: 840, height: 900)),
            ("settings", AnyView(SettingsView(model: model)), CGSize(width: 500, height: 420)),
        ] }
    }
    #endif
}
